import Foundation
import Testing

@testable import TouchbaraCore

/// The bundle id of Chrome, the app the app view is pinned for in these tests.
private let chromeID = BarViewsFixtures.chromeID

/// The bundle id of Safari, the other app whose entry a pin must leave alone.
private let safariID = BarViewsFixtures.safariID

/// The group id of the prebuilt media-keys group, the group a pin of a real group saves.
private let mediaKeys = BarViewsFixtures.mediaKeys

/// A run over a clean file of `document`: the owner the pin goes through, the recorder that counts every read
/// and write that reaches the files, and the bytes that file started with.
private struct CleanRun {
    /// The owner of the run, which writes config.json through `update`.
    let owner: ConfigOwner
    /// The files behind the owner: the store they write over and the counters of the reads and writes.
    let files: RecordingFiles
    /// The bytes the config file held at the start of the run.
    let startBytes: Data

    /// Starts the run the way the launch flow does: the file holds `document` and the owner reads it once at
    /// its start.
    init(_ document: ConfigDocument = BarViewsFixtures.twoGroups) throws {
        startBytes = try document.encoded()
        files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: startBytes]))
        owner = OwnerFixtures.owner(on: startBytes, access: files)
    }
}

/// The running config the adoption tests start from: the bar's main view on media keys and another app's
/// entry for function keys. The owner's document never holds the pins these tests make.
private func runningConfig() -> ConfigDocument {
    BarViewsFixtures.document(mainView: mediaKeys, appMainViews: [safariID: "function-keys"])
}

/// Pinning the app view: `PinWriter.pin` with `.appView` saves the app view as the view of one app through
/// `ConfigOwner.update`, with the same answers as any other pin. The app view is the normal view of an app with a preset
/// while take-over is on, so those fixtures turn take-over off to pin a view that differs. The whole-bar pin of the app
/// view has no app to belong to, so the Default Group writer refuses it before the owner is asked. A pin of a group the
/// config lacks is still refused.
@Suite("Pinning the app view")
struct BarViewsPinWriterTests {
    /// Input: a clean file of the two prebuilt groups and `pin(.appView, appKey: chrome)`. Expected:
    /// `.written`, one write that reached config.json, and the written file holds Chrome's entry as
    /// "touchbara-app-view" with no `mainView`. Why: the app view is saved as text for one app, and the bar's
    /// own main view stays as it was.
    @Test("pinning the app view for an app writes its entry and leaves the main view alone")
    func pinningTheAppViewForAnAppWritesItsEntry() throws {
        let run = try CleanRun(BarViewsFixtures.document(takeOver: false))
        #expect(PinWriter.pin(.appView, appKey: chromeID, owner: run.owner).outcome == .written)
        #expect(run.files.writes == 1, "one write reached the file")
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.appMainViews == [chromeID: "touchbara-app-view"])
        #expect(reread.config.mainView == nil, "the bar's own main view is untouched")
    }

    /// Input: a clean file and `pin(.appView, appKey: chrome)` twice. Expected: `.written` the first time and
    /// `.unchanged` the second, with one write and no read after the first. Why: a repeat of the app view pin
    /// changes nothing, so the owner is not asked to read or write the file again.
    @Test("pinning the app view for an app twice writes once")
    func pinningTheAppViewForAnAppTwiceWritesOnce() throws {
        let run = try CleanRun(BarViewsFixtures.document(takeOver: false))
        #expect(PinWriter.pin(.appView, appKey: chromeID, owner: run.owner).outcome == .written)
        let readsAfterFirst = run.files.reads
        #expect(PinWriter.pin(.appView, appKey: chromeID, owner: run.owner).outcome == .unchanged)
        #expect(run.files.writes == 1, "the repeat wrote nothing")
        #expect(run.files.reads == readsAfterFirst, "the repeat read nothing")
    }

    /// Input: a clean file in which Safari's entry is "media-keys", and `pin(.appView, appKey: chrome)`.
    /// Expected: `.written`, and the written file holds Safari's entry as it was next to Chrome's app view
    /// entry. Why: a pin names one app alone, so every other app's entry survives it.
    @Test("another app's entry survives the app view pin")
    func anotherAppsEntrySurvivesTheAppViewPin() throws {
        var start = BarViewsFixtures.document(takeOver: false)
        start.appMainViews[safariID] = "media-keys"
        let run = try CleanRun(start)
        #expect(PinWriter.pin(.appView, appKey: chromeID, owner: run.owner).outcome == .written)
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.appMainViews == [safariID: "media-keys", chromeID: "touchbara-app-view"])
    }

    /// Input: a clean file and the whole-bar pin of `.appView`, which has no app. Expected: `.refused` with a message, no
    /// write, no read after the start, the file as it was and the document exactly as it was. Why: the app
    /// view belongs to one app, so with no app there is nothing to save it for, and the writer refuses it
    /// before the owner is asked.
    @Test("pinning the app view with no app is refused before the owner is asked")
    func pinningTheAppViewWithNoAppIsRefused() throws {
        let run = try CleanRun()
        let before = run.owner.document
        let readsAtStart = run.files.reads
        let outcome = DefaultGroupWriter.setMainView(.appView, owner: run.owner).outcome
        guard case .refused(let message) = outcome else {
            Issue.record("expected the app view pin with no app to be refused, got \(outcome)")
            return
        }
        #expect(!message.isEmpty, "the refusal says why")
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart, "the owner was never asked")
        #expect(run.files.files.files[OwnerFixtures.fileURL] == run.startBytes, "the file is still as it was")
        #expect(run.owner.document == before, "the document is exactly what it was")
    }

    /// Input: a file whose `bar.returnSeconds` is 3, a value the reader warns about, and `pin(.appView,
    /// appKey: chrome)`. Expected: `.heldInMemory(.fileHasWarnings)`, no write, the file exactly as it was,
    /// and the owner's document holding the app view entry. Why: the owner never writes over a value it was
    /// warned about, so the app view pin stays in memory for a later write to take out, as every other pin
    /// does.
    @Test("an app view pin on a file with a bad value is held in memory")
    func anAppViewPinOnAFileWithABadValueIsHeldInMemory() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(BarViewsFixtures.document(takeOver: false))
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == .fileHasWarnings, "a file with a bad value is never written over")
        let outcome = PinWriter.pin(.appView, appKey: chromeID, owner: owner).outcome
        #expect(outcome == .heldInMemory(.fileHasWarnings))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the file is exactly what it was")
        #expect(owner.document.appMainViews[chromeID] == "touchbara-app-view", "the pin is kept in memory")
    }

    /// Input: a clean file and `pin(gone, appKey: chrome)`, a group the config does not have. Expected:
    /// `.refused` with a message that names the group, no write, and the document as it was. Why: a pin of a
    /// group the config lacks is refused whoever it is for, as it always was.
    @Test("pinning a group the config lacks for one app is refused")
    func pinningAMissingGroupForOneAppIsRefused() throws {
        let run = try CleanRun()
        let gone = try BarViewsFixtures.groupID("gone")
        let before = run.owner.document
        let outcome = PinWriter.pin(gone, appKey: chromeID, owner: run.owner).outcome
        guard case .refused(let message) = outcome else {
            Issue.record("expected the pin of a missing group to be refused, got \(outcome)")
            return
        }
        #expect(message.contains("gone"), "the message names the group")
        #expect(run.files.writes == 0)
        #expect(run.owner.document == before, "the document is exactly what it was")
    }

    /// Input: a clean file and `pin(mediaKeys, appKey: chrome)`. Expected: `.written`, and the written file
    /// holds Chrome's entry as "media-keys" with no `mainView`. Why: a pin of a real group for one app is
    /// saved as it was before the app view existed, so the app view change must not alter it.
    @Test("pinning a real group for one app still writes that group")
    func pinningARealGroupForOneAppStillWrites() throws {
        let run = try CleanRun()
        #expect(PinWriter.pin(mediaKeys, appKey: chromeID, owner: run.owner).outcome == .written)
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.appMainViews == [chromeID: "media-keys"])
        #expect(reread.config.mainView == nil, "the bar's own main view is untouched")
    }

    /// Input: a clean file with take-over off, `pin(.appView, appKey: chrome)`, and then Chrome's view list
    /// built from the owner's document and from the file the pin wrote. Expected: `.written`, and the main
    /// view is the app view both times. Why: with take-over off only a pin brings the app view to the bar, so
    /// this follows a pin from the owner to the file and back to the bar.
    @Test("with take-over off a pinned app view is the main view, from the owner and from the file")
    func aPinnedAppViewIsTheMainViewFromTheOwnerAndTheFile() throws {
        let run = try CleanRun(BarViewsFixtures.document(takeOver: false))
        #expect(PinWriter.pin(.appView, appKey: chromeID, owner: run.owner).outcome == .written)
        let fromOwner = BarViews(document: run.owner.document, frontBundleID: chromeID)
        #expect(fromOwner.main == .appView)
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(BarViews(document: reread.config, frontBundleID: chromeID).main == .appView)
    }
}

/// Adopting the app view pin into the running config: a pin the owner took (`.written` or `.heldInMemory`)
/// becomes that app's own entry in the running config, while the bar's main view and every other app's entry
/// stay as they were. A refused or unchanged pin leaves the running config exactly as it was.
@Suite("Adopting the app view pin")
struct BarViewsPinAdoptionTests {
    /// Input: the running config, the app view pinned for Chrome, and the outcome `.written`. Expected: the
    /// running config with only Chrome's entry set to "touchbara-app-view". Why: the pin reached the file, so
    /// the run takes it as Chrome's own entry, and nothing else of the run moves.
    @Test("a written app view pin sets only that app's entry")
    func aWrittenAppViewPinSetsOnlyThatAppsEntry() {
        let running = runningConfig()
        let adopted = PinAdoption.running(
            running, appKey: chromeID, operation: .save(.appView), outcome: .written)
        var expected = running
        expected.appMainViews[chromeID] = "touchbara-app-view"
        #expect(adopted == expected, "the app view pin is the only change of the running config")
        #expect(adopted.mainView == mediaKeys, "the bar's own main view is untouched")
        #expect(adopted.appMainViews[safariID] == "function-keys", "the other app keeps its entry")
    }

    /// Input: the running config, the app view pinned for Chrome, and the outcome
    /// `.heldInMemory(.fileChanged)`. Expected: the same result as a written pin, with only Chrome's entry
    /// set to "touchbara-app-view". Why: the owner keeps a held pin for this run, so the run adopts it just
    /// as it adopts a written one.
    @Test("a pin held in memory sets only that app's entry")
    func aPinHeldInMemorySetsOnlyThatAppsEntry() {
        let running = runningConfig()
        let adopted = PinAdoption.running(
            running, appKey: chromeID, operation: .save(.appView), outcome: .heldInMemory(.fileChanged))
        var expected = running
        expected.appMainViews[chromeID] = "touchbara-app-view"
        #expect(adopted == expected, "the app view pin is the only change of the running config")
        #expect(adopted.mainView == mediaKeys, "the bar's own main view is untouched")
        #expect(adopted.appMainViews[safariID] == "function-keys", "the other app keeps its entry")
    }

    /// Input: the running config, the app view pinned for Chrome, and the outcome `.refused` with a message.
    /// Expected: the running config exactly as it was. Why: a refusal is no pin the owner took, so no field
    /// of the run moves, the pin least of all.
    @Test("a refused app view pin leaves the running config exactly as it was")
    func aRefusedAppViewPinLeavesTheRunningConfigAsItWas() {
        let running = runningConfig()
        let adopted = PinAdoption.running(
            running, appKey: chromeID, operation: .save(.appView), outcome: .refused(message: "no app"))
        #expect(adopted == running)
    }

    /// Input: the running config, the app view pinned for Chrome, and the outcome `.unchanged`. Expected: the
    /// running config exactly as it was. Why: an unchanged pin was already in the document, so no new value
    /// arrived and the run keeps what it had.
    @Test("an unchanged app view pin leaves the running config exactly as it was")
    func anUnchangedAppViewPinLeavesTheRunningConfigAsItWas() {
        let running = runningConfig()
        let adopted = PinAdoption.running(
            running, appKey: chromeID, operation: .save(.appView), outcome: .unchanged)
        #expect(adopted == running)
    }

    /// Input: the running config with Chrome's entry already "media-keys", and the app view pinned for Chrome
    /// as written. Expected: Chrome's entry is "touchbara-app-view", Safari's entry is unchanged and the main
    /// view is still media keys. Why: a pin of the app view replaces that app's own earlier entry and no
    /// other entry.
    @Test("a written app view pin replaces only the app's own earlier entry")
    func aWrittenAppViewPinReplacesOnlyTheAppsOwnEarlierEntry() {
        var running = runningConfig()
        running.appMainViews[chromeID] = "media-keys"
        let adopted = PinAdoption.running(
            running, appKey: chromeID, operation: .save(.appView), outcome: .written)
        #expect(adopted.appMainViews == [safariID: "function-keys", chromeID: "touchbara-app-view"])
        #expect(adopted.mainView == mediaKeys)
    }
}
