import Foundation
import Testing

@testable import TouchbaraCore

/// Chrome and Safari, the apps the batch tests change, and the two groups they pick and keep.
private let chromeID = BarViewsFixtures.chromeID
private let safariID = BarViewsFixtures.safariID
private let mediaKeys = BarViewsFixtures.mediaKeys
private let functionKeys = BarViewsFixtures.functionKeys

/// A run over a clean file of `document`: the owner the batch goes through, the recorder that counts
/// every read and write that reaches the file, and the bytes the file started with.
private struct CleanBatchRun {
    /// The owner of the run, which writes config.json through `update`.
    let owner: ConfigOwner
    /// The files behind the owner, with the counters of the reads and writes that reached them.
    let files: RecordingFiles
    /// The bytes the config file held at the start of the run.
    let startBytes: Data

    /// Starts the run the way the launch flow does: the file holds `document`, and the owner reads it
    /// once at its start.
    init(_ document: ConfigDocument) throws {
        startBytes = try document.encoded()
        files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: startBytes]))
        owner = OwnerFixtures.owner(on: startBytes, access: files)
    }
}

/// The coding group marked for Safari, which Chrome may not pick, since its marked app is Safari.
private func codingMarkedForSafari() throws -> BarGroup {
    let coding = try BarViewsFixtures.codingGroup()
    return BarGroup(
        id: coding.id, name: coding.name, symbol: coding.symbol, items: coding.items, app: safariID)
}

/// A batch of app choices is one owner update. Its changes are decided in order on the owner's
/// document, written in one write when the file takes them, and reported per app, so the running
/// config adopts the same operations. A view the file lacks refuses the whole batch before the
/// owner is asked.
@Suite("Writing several app choices in one write")
struct AppChoiceWriterSaveTests {
    /// Input: a clean file in which Chrome has media keys and Safari has function keys, and one batch
    /// that picks function keys for Chrome and removes Safari's choice. Expected: `.written`, one
    /// write, the file holding only Chrome's entry, and the operations save for Chrome and delete for
    /// Safari. Why: several changes reach the file together in one write.
    @Test("several changes are written in one write, each with its own operation")
    func severalChangesAreWrittenInOneWrite() throws {
        let start = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue, safariID: functionKeys.rawValue])
        let run = try CleanBatchRun(start)
        let report = AppChoiceWriter.apply(
            changes: [
                AppChoiceChange(bundleID: chromeID, view: functionKeys),
                AppChoiceChange(bundleID: safariID, view: nil)
            ],
            owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operations == [chromeID: .save(functionKeys), safariID: .delete])
        #expect(run.files.writes == 1, "the two changes reached the file in one write")
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.appMainViews == [chromeID: functionKeys.rawValue])
    }

    /// Input: a clean file in which Chrome has media keys, and a batch whose only change is Chrome's
    /// change to the normal view, which is a removal. Expected: `.written` with the delete, and no
    /// entry left for Chrome. Why: a removal in a batch deletes the entry as the Settings remove does,
    /// so the two routes agree.
    @Test("a removal in a batch deletes the entry, as the Settings remove does")
    func aRemovalInABatchDeletesTheEntry() throws {
        let run = try CleanBatchRun(BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue]))
        let report = AppChoiceWriter.apply(
            changes: [AppChoiceChange(bundleID: chromeID, view: nil)], owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operations == [chromeID: .delete])
        #expect(run.owner.document.appMainViews[chromeID] == nil)
    }

    /// Input: a clean file in which Chrome has media keys, and a batch that picks media keys for
    /// Chrome, which it already has, and removes Safari, which has no entry. Expected: `.unchanged`,
    /// no write, and no read after the start. Why: a batch that changes nothing is not written, and
    /// the owner is not asked to read the file again.
    @Test("a batch that changes nothing writes nothing and reads nothing")
    func aBatchThatChangesNothingWritesNothing() throws {
        let run = try CleanBatchRun(BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue]))
        let readsAtStart = run.files.reads
        let report = AppChoiceWriter.apply(
            changes: [
                AppChoiceChange(bundleID: chromeID, view: mediaKeys),
                AppChoiceChange(bundleID: safariID, view: nil)
            ],
            owner: run.owner)
        #expect(report.outcome == .unchanged)
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart, "the owner was never asked to read or write the file")
    }

    /// Input: a clean file in which Chrome has media keys, and a batch that picks the coding group for
    /// Chrome, a group Safari marks, and function keys for Safari. Expected: `.written`, Chrome's
    /// operation `.leave` and Safari's save, and Chrome's media keys still in the file. Why: a pick
    /// that the group rule refuses is left alone while the rest of the batch is written.
    @Test("a pick the group rule refuses is left alone while the rest of the batch is written")
    func aRefusedPickIsLeftAloneWhileTheRestIsWritten() throws {
        let coding = try codingMarkedForSafari()
        let start = BarViewsFixtures.document(
            groups: PrebuiltGroups.all + [coding], appMainViews: [chromeID: mediaKeys.rawValue])
        let run = try CleanBatchRun(start)
        let report = AppChoiceWriter.apply(
            changes: [
                AppChoiceChange(bundleID: chromeID, view: coding.id),
                AppChoiceChange(bundleID: safariID, view: functionKeys)
            ],
            owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operations == [chromeID: .leave, safariID: .save(functionKeys)])
        let expected = [chromeID: mediaKeys.rawValue, safariID: functionKeys.rawValue]
        #expect(run.owner.document.appMainViews == expected)
    }

    /// Input: a clean file in which Chrome has media keys and holds no coding group, and a batch that
    /// picks the coding group for Chrome and function keys for Safari. Expected: `.refused` with the
    /// reason a single pin gives, no operation, no write, no read after the start, and the owner's
    /// document as it was. Why: a view the file lacks is refused before the owner is asked, so nothing
    /// of the batch reaches the file.
    @Test("a pick of a group the file lacks refuses the whole batch before the owner is asked")
    func aPickOfAMissingGroupRefusesTheWholeBatch() throws {
        let run = try CleanBatchRun(BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue]))
        let readsAtStart = run.files.reads
        let coding = try BarViewsFixtures.groupID("coding")
        let report = AppChoiceWriter.apply(
            changes: [
                AppChoiceChange(bundleID: chromeID, view: coding),
                AppChoiceChange(bundleID: safariID, view: functionKeys)
            ],
            owner: run.owner)
        let reason = "The config has no group 'coding' to pin as the main view."
        #expect(report.outcome == .refused(message: reason))
        #expect(report.operations.isEmpty)
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart, "the owner was never asked to read or write the file")
        #expect(run.owner.document.appMainViews == [chromeID: mediaKeys.rawValue])
    }

    /// Input: a file that holds a value the reader warns about, with Chrome and Safari on media keys,
    /// and a batch that picks function keys for Chrome and removes Safari. Expected:
    /// `.heldInMemory(.fileHasWarnings)`, no write, the owner's document holding both changes, and the
    /// running config adopting both operations while its bar's main view stays. Why: a batch the file
    /// cannot take is kept in memory for the run, and the running config takes what the owner took.
    @Test("a batch held in memory is adopted by the running config, and nothing else of it moves")
    func aBatchHeldInMemoryIsAdoptedByTheRunningConfig() throws {
        let start = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue, safariID: mediaKeys.rawValue])
        let bytes = try OwnerFixtures.badReturnSecondsFile(start)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let report = AppChoiceWriter.apply(
            changes: [
                AppChoiceChange(bundleID: chromeID, view: functionKeys),
                AppChoiceChange(bundleID: safariID, view: nil)
            ],
            owner: owner)
        #expect(report.outcome == .heldInMemory(.fileHasWarnings))
        #expect(files.writes.isEmpty)
        #expect(owner.document.appMainViews == [chromeID: functionKeys.rawValue])
        var running = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue, safariID: mediaKeys.rawValue])
        running.mainView = mediaKeys
        let adopted = PinAdoption.running(running, operations: report.operations, outcome: report.outcome)
        #expect(adopted.appMainViews == [chromeID: functionKeys.rawValue])
        #expect(adopted.mainView == mediaKeys, "the bar's main view does not move")
    }

    /// Input: a running config with Chrome and Safari on media keys, and the operations save function
    /// keys for Chrome and delete for Safari. Expected: a refused or unchanged outcome gives back the
    /// running config as it went in, and a written or held outcome applies both operations. Why: only
    /// an outcome that reached the run changes the running config.
    @Test("the running config adopts several app choices only when the outcome reached the run")
    func theRunningConfigAdoptsSeveralChoicesOnlyWhenTheyReachedTheRun() {
        let running = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue, safariID: mediaKeys.rawValue])
        let operations: [String: AppChoiceOperation] = [chromeID: .save(functionKeys), safariID: .delete]
        let applied = [chromeID: functionKeys.rawValue]
        let refused = ConfigUpdateOutcome.refused(message: "No.")
        #expect(PinAdoption.running(running, operations: operations, outcome: refused) == running)
        #expect(PinAdoption.running(running, operations: operations, outcome: .unchanged) == running)
        let written = PinAdoption.running(running, operations: operations, outcome: .written)
        #expect(written.appMainViews == applied)
        let held = ConfigUpdateOutcome.heldInMemory(.fileHasWarnings)
        #expect(PinAdoption.running(running, operations: operations, outcome: held).appMainViews == applied)
    }
}
