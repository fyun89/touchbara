import Foundation
import Testing

@testable import TouchbaraCore

/// The bundle id of Chrome, an app with a preset, whose entry the removal tests take away.
private let chromeID = BarViewsFixtures.chromeID

/// The bundle id of Safari, the other app whose entry a removal must leave alone.
private let safariID = BarViewsFixtures.safariID

/// The group id of the prebuilt media-keys group, the view the removal tests save for an app.
private let mediaKeys = BarViewsFixtures.mediaKeys

/// A run over a clean file of `document`: the owner the removal goes through, the recorder that counts every read and
/// write that reaches the files, and the bytes that file started with.
private struct CleanRun {
    /// The owner of the run, which writes config.json through `update`.
    let owner: ConfigOwner
    /// The files behind the owner: the store they write over and the counters of the reads and writes.
    let files: RecordingFiles
    /// The bytes the config file held at the start of the run.
    let startBytes: Data

    /// Starts the run the way the launch flow does: the file holds `document` and the owner reads it once at its start.
    init(_ document: ConfigDocument) throws {
        startBytes = try document.encoded()
        files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: startBytes]))
        owner = OwnerFixtures.owner(on: startBytes, access: files)
    }
}

/// Removing an app's own choice (the Settings remove) is the choice of the app's normal view, so it goes through the
/// same rule as a pin: the entry is deleted and the bar's main view is left alone. A removal with no entry changes
/// nothing, and a removal the owner holds in memory is still the run's change.
@Suite("Removing an app's own choice of view")
struct AppChoiceWriterTests {
    /// Input: a clean file in which Chrome has media keys and Safari has function keys, and the removal of Chrome.
    /// Expected: `.written` with the delete as the operation, one write, the file holding only Safari's entry, and no
    /// main view. Why: removing an app's choice deletes that app's entry and nothing else of the file.
    @Test("removing an app's entry deletes it and leaves every other entry alone")
    func removingAnAppsEntryDeletesIt() throws {
        let start = BarViewsFixtures.document(appMainViews: [
            chromeID: mediaKeys.rawValue, safariID: PrebuiltGroups.functionKeys.id.rawValue
        ])
        let run = try CleanRun(start)
        let report = AppChoiceWriter.remove(bundleID: chromeID, owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .delete)
        #expect(run.files.writes == 1, "one write reached the file")
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.appMainViews == [safariID: PrebuiltGroups.functionKeys.id.rawValue])
        #expect(reread.config.mainView == nil, "the bar's own main view is untouched")
    }

    /// Input: a clean file with take-over on, Chrome's entry the app view, which already equals its normal view, and the
    /// removal of Chrome. Expected: `.written` with the delete as the operation, and no entry left for Chrome. Why: the
    /// matrix's "remove" column deletes an entry whether it differs from the normal view or equals it, so a Settings
    /// remove of an app on its normal view still removes the app's choice.
    @Test("removing an entry that equals the normal view deletes it")
    func removingAnEntryThatEqualsTheNormalViewDeletesIt() throws {
        let run = try CleanRun(BarViewsFixtures.document(appMainViews: [chromeID: GroupID.appView.rawValue]))
        let report = AppChoiceWriter.remove(bundleID: chromeID, owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .delete)
        #expect(run.owner.document.appMainViews[chromeID] == nil)
    }

    /// Input: a clean file with take-over off, and Chrome's entry the app view, which is an ordinary view with take-over
    /// off, and the removal of Chrome. Expected: `.written` with the delete. Why: the removal does not depend on take-over,
    /// since it chooses the app's normal view, and that is the bar's main view with take-over off.
    @Test("removing an app view entry with take-over off deletes it too")
    func removingAnAppViewEntryWithTakeOverOffDeletesIt() throws {
        let start = BarViewsFixtures.document(
            appMainViews: [chromeID: GroupID.appView.rawValue], takeOver: false)
        let run = try CleanRun(start)
        let report = AppChoiceWriter.remove(bundleID: chromeID, owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .delete)
        #expect(run.owner.document.appMainViews[chromeID] == nil)
    }

    /// Input: a clean file with no entries, and the removal of Chrome. Expected: `.unchanged` with the leave as the
    /// operation, no write, and no read after the start. Why: an app with no choice of its own has nothing to remove, so
    /// the owner is not asked to read or write the file.
    @Test("removing an app with no entry changes nothing and reads nothing")
    func removingWithNoEntryChangesNothing() throws {
        let run = try CleanRun(BarViewsFixtures.document())
        let readsAtStart = run.files.reads
        let report = AppChoiceWriter.remove(bundleID: chromeID, owner: run.owner)
        #expect(report.outcome == .unchanged)
        #expect(report.operation == .leave)
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart, "the owner was never asked to read or write the file")
    }

    /// Input: a file that holds a value the reader warns about, with Chrome's entry media keys, and the removal of
    /// Chrome. Expected: `.heldInMemory(.fileHasWarnings)`, no write, the file exactly as it was, and the owner's document
    /// without the entry. Why: a removal the file cannot take is kept in memory for this run, as a pin is, and written
    /// later with the next write that can take it.
    @Test("a removal on a file with a bad value is held in memory")
    func aRemovalOnAFileWithABadValueIsHeldInMemory() throws {
        let start = BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])
        let bytes = try OwnerFixtures.badReturnSecondsFile(start)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let report = AppChoiceWriter.remove(bundleID: chromeID, owner: owner)
        #expect(report.outcome == .heldInMemory(.fileHasWarnings))
        #expect(report.operation == .delete)
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the file is exactly what it was")
        #expect(owner.document.appMainViews[chromeID] == nil, "the removal is kept in memory")
    }
}
