import Foundation
import Testing

@testable import TouchbaraCore

/// The group id of the prebuilt media-keys group, the group these tests pin.
private let mediaKeys = PrebuiltGroups.mediaKeys.id

/// The group id of the prebuilt function-keys group, the first group of the file these tests write.
private let functionKeys = PrebuiltGroups.functionKeys.id

/// The bundle id of the app the pin tests pin for. It has no preset, so its normal view is the bar's main view.
private let appKey = "com.example.app"

/// The bundle id of Chrome, an app with a preset, whose normal view is its app view while take-over is on.
private let chromeID = BarViewsFixtures.chromeID

/// The group id of `text`, or a loud failure that names it, so a typo in a test id cannot pass as nil.
private func groupID(_ text: String) throws -> GroupID {
    try #require(GroupID(text), "'\(text)' is not a group id")
}

/// A run over a clean file of `OwnerFixtures.baseDocument`: the owner the pin goes through, the recorder
/// that counts every read and write that reaches the files, and the bytes that file started with.
private struct CleanRun {
    /// The owner of the run, which writes config.json through `update`.
    let owner: ConfigOwner
    /// The files behind the owner: the store they write over and the counters of the reads and writes.
    let files: RecordingFiles
    /// The bytes the config file held at the start of the run.
    let startBytes: Data

    /// Starts the run the way the launch flow does: the file holds `OwnerFixtures.baseDocument` and the
    /// owner reads it once at its start.
    init() throws {
        startBytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: startBytes]))
        owner = OwnerFixtures.owner(on: startBytes, access: files)
    }

    /// Starts the run on `document` the way the launch flow does, with the owner reading the file once at its start.
    init(_ document: ConfigDocument) throws {
        startBytes = try document.encoded()
        files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: startBytes]))
        owner = OwnerFixtures.owner(on: startBytes, access: files)
    }
}

/// The pin writer saves the pin of one app through `ConfigOwner.update` and hands back the owner's outcome with the
/// operation it applied. A view other than the app's normal view is saved for the app in `bar.appMainViews`, and the
/// normal view deletes the entry, so the bar's main view is never written here. A group the config has no group for is
/// refused before the owner is asked at all. Everything else is the owner's: a file with warnings, a blocked run and a
/// file another hand changed keep the pin in memory only. The pin of the whole bar's main view, for an app with no
/// buttons of its own, is the Default Group writer's (`DefaultGroupMainViewWriterTests`).
@Suite("Pinning a view for one app")
struct PinWriterTests {
    /// Input: a clean file and `pin(mediaKeys)` for `appKey`. Expected: `.written`, the written file holds
    /// `appMainViews` with that bundle id and media keys, and its `mainView` is still nil. Why: the pin of one app
    /// names that app only, so the bar's own main view is left alone.
    @Test("pinning for one app writes the app main view and leaves the main view alone")
    func pinningForOneAppWritesTheAppMainView() throws {
        let run = try CleanRun()
        let outcome = PinWriter.pin(mediaKeys, appKey: appKey, owner: run.owner).outcome
        #expect(outcome == .written)
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.appMainViews == [appKey: "media-keys"])
        #expect(reread.config.mainView == nil, "the bar's own main view is untouched")
        #expect(run.owner.document.mainView == nil, "and the document it holds agrees")
    }

    /// Input: a clean file and `pin(gone)` for `appKey`, which no group of the config has. Expected: `.refused` with
    /// the message that names the id, no write, no read, the file as it was and the document exactly as it was. Why:
    /// the writer refuses the pin before it calls `update`, so the owner is never asked to save a view the bar has no
    /// group for.
    @Test("pinning a group the config does not have is refused")
    func pinningAGroupTheConfigDoesNotHaveIsRefused() throws {
        let run = try CleanRun()
        let gone = try groupID("gone")
        let before = run.owner.document
        let readsAtStart = run.files.reads
        let outcome = PinWriter.pin(gone, appKey: appKey, owner: run.owner).outcome
        guard case .refused(let message) = outcome else {
            Issue.record("expected the pin to be refused, got \(outcome)")
            return
        }
        #expect(message == "The config has no group '\(gone.rawValue)' to pin as the main view.")
        #expect(message.contains(gone.rawValue), Comment(rawValue: message))
        #expect(run.files.writes == 0)
        #expect(
            run.files.files.files[OwnerFixtures.fileURL] == run.startBytes, "the file is still what it was")
        #expect(run.files.reads == readsAtStart, "the owner was never asked to write the pin")
        #expect(run.owner.document == before, "the document is exactly what it was")
    }

    /// Input: a clean file with take-over on, Chrome with media keys saved, and the pin of the app view, which is
    /// Chrome's normal view. Expected: `.written`, the operation is the delete, and the written file holds no entry for
    /// Chrome while its main view stays nil. Why: a pin of the normal view removes the app's own choice, so the app
    /// shows its normal view again, and the bar's main view is not touched.
    @Test("pinning the normal view of an app deletes its entry")
    func pinningTheNormalViewDeletesTheEntry() throws {
        let run = try CleanRun(BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue]))
        let report = PinWriter.pin(.appView, appKey: chromeID, owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .delete)
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.appMainViews.isEmpty, "the entry is gone from the file")
        #expect(reread.config.mainView == nil, "the bar's own main view is untouched")
    }

    /// Input: a clean file with take-over on and no entries, and the pin of the app view, which is Chrome's normal
    /// view. Expected: `.unchanged` with the leave as the operation, and no write and no read after the start. Why: a
    /// pin of the normal view with no entry to remove changes nothing, so the owner is not asked again.
    @Test("pinning the normal view with no entry changes nothing")
    func pinningTheNormalViewWithNoEntryChangesNothing() throws {
        let run = try CleanRun(BarViewsFixtures.document())
        let readsAtStart = run.files.reads
        let report = PinWriter.pin(.appView, appKey: chromeID, owner: run.owner)
        #expect(report.outcome == .unchanged)
        #expect(report.operation == .leave)
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart, "the owner was never asked to read or write the file")
    }

    /// Input: a file with a value the reader warns about, Chrome with media keys saved, and the pin of the normal view.
    /// Expected: `.heldInMemory(.fileHasWarnings)`, no write, the file exactly as it was, and the owner's document with
    /// the entry deleted. Why: a delete the file cannot take is kept in memory for this run, as every pin is.
    @Test("a delete on a file with a bad value is held in memory")
    func aDeleteOnAFileWithABadValueIsHeldInMemory() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(
            BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue]))
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let outcome = PinWriter.pin(.appView, appKey: chromeID, owner: owner).outcome
        #expect(outcome == .heldInMemory(.fileHasWarnings))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the file is exactly what it was")
        #expect(owner.document.appMainViews[chromeID] == nil, "the delete is kept in memory")
    }

    /// Input: a clean file with take-over on, Chrome with the app view saved, and the pin of media keys for Chrome.
    /// Expected: `.written`, the operation is the save of media keys, and the file holds Chrome's entry as media keys.
    /// Why: a view other than the normal one replaces the app's earlier entry, whatever that entry was.
    @Test("pinning another view replaces the app's earlier entry")
    func pinningAnotherViewReplacesTheEntry() throws {
        let run = try CleanRun(BarViewsFixtures.document(appMainViews: [chromeID: GroupID.appView.rawValue]))
        let report = PinWriter.pin(mediaKeys, appKey: chromeID, owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .save(mediaKeys))
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.appMainViews == [chromeID: mediaKeys.rawValue])
    }

    /// Input: a clean file and `pin(functionKeys)` for `appKey`, which is the first group and so the normal view of an
    /// app with no preset. Expected: `.unchanged` with the leave as the operation, and no write. Why: the first group
    /// is the normal view of an app with no entry, so pinning it asks the owner for nothing.
    @Test("pinning the first group for an app with no preset and no entry changes nothing")
    func pinningTheFirstGroupForAnAppWithNoEntryChangesNothing() throws {
        let run = try CleanRun()
        let report = PinWriter.pin(functionKeys, appKey: appKey, owner: run.owner)
        #expect(report.outcome == .unchanged)
        #expect(report.operation == .leave)
        #expect(run.files.writes == 0)
    }

    /// Input: a clean file and `pin(mediaKeys)` for `appKey`, which the owner writes, with one subscriber. Expected: one
    /// event for that subscriber, carrying the entry the file now holds. Why: a pin of one app is one write that reached
    /// the file, so it is news once for the open views that subscribe.
    @Test("a pin for one app tells a subscriber once")
    func aPinForOneAppTellsASubscriberOnce() throws {
        let run = try CleanRun()
        let log = WriteLog()
        run.owner.subscribe(log.handler("Settings"))
        #expect(PinWriter.pin(mediaKeys, appKey: appKey, owner: run.owner).outcome == .written)
        let events = log.events(of: "Settings")
        #expect(events.count == 1, "one write is one event")
        #expect(events.first?.document.appMainViews[appKey] == mediaKeys.rawValue)
        #expect(events.first?.data == run.files.files.files[OwnerFixtures.fileURL], "the written bytes")
    }
}
