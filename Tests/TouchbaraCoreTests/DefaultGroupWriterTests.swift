import Foundation
import Testing

@testable import TouchbaraCore

/// The group id of the prebuilt function-keys group, the first group of a new file.
private let functionKeys = PrebuiltGroups.functionKeys.id

/// The group id of the prebuilt media-keys group, the second group of a new file.
private let mediaKeys = PrebuiltGroups.mediaKeys.id

/// The bundle id of Chrome, an app with a preset whose entry some tests save.
private let chromeID = BarViewsFixtures.chromeID

/// A run over a clean file of `document`: the owner the Default Group writes go through, the recorder that counts
/// every read and write that reaches the files, and the bytes that file started with.
private struct CleanRun {
    /// The owner of the run, which writes config.json through `update`.
    let owner: ConfigOwner
    /// The files behind the owner: the store they write over and the counters of the reads and writes.
    let files: RecordingFiles
    /// The bytes the config file held at the start of the run.
    let startBytes: Data

    /// Starts the run the way the launch flow does: the file holds `document` and the owner reads it once at its start.
    init(_ document: ConfigDocument = OwnerFixtures.baseDocument) throws {
        startBytes = try document.encoded()
        files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: startBytes]))
        owner = OwnerFixtures.owner(on: startBytes, access: files)
    }
}

/// `base` with the three fields that name the bar's views set as given: `mainView`, `secondaryGroup` and take-over.
private func viewFields(
    _ base: ConfigDocument = OwnerFixtures.baseDocument, mainView: GroupID?, secondary: GroupID? = nil,
    takeOver: Bool
) -> ConfigDocument {
    var document = base
    document.mainView = mainView
    document.secondaryGroup = secondary
    document.appViewsTakeOver = takeOver
    return document
}

/// The whole bar's main view, which the Settings pop-up picks and a pin of an app with no buttons of its own sets. It
/// writes `bar.mainView` only, so it is the Default Group when that is a group, and the Secondary Group under App
/// Group.
/// A group the config does not have is refused before the owner is asked, and the app view has no whole-bar meaning.
@Suite("The whole bar's main view, written by the Default Group writer")
struct DefaultGroupMainViewWriterTests {
    /// Input: a clean file of the base document and `setMainView(mediaKeys)`. Expected: `.written` with the operation
    /// that sets the main view, one write that reached config.json, the written bytes read back as the owner's document
    /// with `mainView` media keys, and the owner's document holding it. Why: a change of the main view is an ordinary
    /// update, so it reaches the file like any other change of a file that may be written.
    @Test("setting the main view writes it to the file")
    func settingTheMainViewWritesItToTheFile() throws {
        let run = try CleanRun()
        let report = DefaultGroupWriter.setMainView(mediaKeys, owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .setMainView(mediaKeys))
        #expect(OwnerFixtures.writtenNames(run.files.files) == ["config.json"])
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        #expect(ConfigParser.parse(written) == .document(run.owner.document))
        #expect(run.owner.document.mainView == mediaKeys)
    }

    /// Input: a clean file with no `bar.mainView` and `setMainView(functionKeys)`, which is the first group of the
    /// file.
    /// Expected: `.written` and the written file holds `mainView` as "function-keys". Why: the first group is written
    /// explicitly, so it survives a later reorder that would move the first group.
    @Test("setting the first group writes it explicitly")
    func settingTheFirstGroupWritesItExplicitly() throws {
        let run = try CleanRun()
        #expect(run.owner.document.mainView == nil, "the file names no main view")
        let report = DefaultGroupWriter.setMainView(functionKeys, owner: run.owner)
        #expect(report.outcome == .written, "the first group is still a main view worth saving")
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.mainView == functionKeys)
    }

    /// Input: a file whose `bar.mainView` is already media keys, and `setMainView(mediaKeys)` twice. Expected:
    /// `.unchanged` both times, no write and no read after the one at the start. Why: a main view that is already set
    /// changes nothing, so nothing is read or written for it.
    @Test("setting the main view that is already set writes nothing")
    func settingTheMainViewThatIsAlreadySetWritesNothing() throws {
        let bytes = try viewFields(mainView: mediaKeys, takeOver: true).encoded()
        let files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let readsAtStart = files.reads
        #expect(DefaultGroupWriter.setMainView(mediaKeys, owner: owner).outcome == .unchanged)
        #expect(
            DefaultGroupWriter.setMainView(mediaKeys, owner: owner).outcome == .unchanged,
            "a repeat changes nothing again")
        #expect(files.writes == 0)
        #expect(files.reads == readsAtStart, "no read was made for the unchanged main view")
        #expect(owner.document.mainView == mediaKeys, "the main view is still the one it was")
    }

    /// Input: a clean file and `setMainView(gone)`, which no group of the config has. Expected: `.refused` with the
    /// message that names the id, no write, no read, and the document exactly as it was. Why: the writer refuses the
    /// group before it calls `update`, so the owner is never asked to save a view the bar has no group for.
    @Test("setting a group the config does not have is refused")
    func settingAGroupTheConfigDoesNotHaveIsRefused() throws {
        let run = try CleanRun()
        let gone = try BarViewsFixtures.groupID("gone")
        let before = run.owner.document
        let readsAtStart = run.files.reads
        let outcome = DefaultGroupWriter.setMainView(gone, owner: run.owner).outcome
        guard case .refused(let message) = outcome else {
            Issue.record("expected the main view to be refused, got \(outcome)")
            return
        }
        #expect(message == "The config has no group '\(gone.rawValue)' to pin as the main view.")
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart, "the owner was never asked to write the main view")
        #expect(run.owner.document == before, "the document is exactly what it was")
    }

    /// Input: the app view, which is no group of the config, and `setMainView(.appView)`. Expected: `.refused` with a
    /// message that says the app view belongs to one app, no write and no read. Why: the app view has no meaning for
    /// the
    /// whole bar, so the writer refuses it before the owner is asked.
    @Test("the app view is refused for the whole bar before the owner is asked")
    func theAppViewIsRefusedForTheWholeBar() throws {
        let run = try CleanRun()
        let readsAtStart = run.files.reads
        let outcome = DefaultGroupWriter.setMainView(.appView, owner: run.owner).outcome
        #expect(
            outcome
                == .refused(message: "The app view can only be pinned for one app, not for the whole bar."))
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart, "the owner was never asked")
    }

    /// Input: a file whose `bar.returnSeconds` is 3, a value the reader warns about, and `setMainView(mediaKeys)`.
    /// Expected: `.heldInMemory(.fileHasWarnings)`, no write, the file exactly as it was, and the document holding the
    /// main view. Why: the owner never writes over a value it was warned about, so the change stays in memory
    /// for a later write to take out.
    @Test("a main view on a file with a bad value is held in memory")
    func aMainViewOnAFileWithABadValueIsHeldInMemory() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == .fileHasWarnings, "a file with a bad value is never written over")
        let outcome = DefaultGroupWriter.setMainView(mediaKeys, owner: owner).outcome
        #expect(outcome == .heldInMemory(.fileHasWarnings))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the file is exactly what it was")
        #expect(owner.document.mainView == mediaKeys, "the main view is kept in memory")
    }

    /// Input: a start whose access is blocked for the run, over a store that holds a clean file, and one main view.
    /// Expected: `.heldInMemory(.blocked(message:))` with the same message, no read and no write at all, and the
    /// document holding the main view. Why: once the launch flow blocked the file it is not used for the rest
    /// of the run, and the main view stays in memory.
    @Test("a main view on a blocked run is held in memory and never reaches the file")
    func aMainViewOnABlockedRunIsHeldInMemory() throws {
        let message = "Could not write the new config file: test."
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let store = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let state = ConfigFileAccessState.blocked(message: message)
        let startup = OwnerFixtures.startup(config: .defaults, message: message, access: state)
        let access = GatedConfigFiles(base: store, state: state)
        let owner = OwnerFixtures.owner(startup: startup, access: access)
        let outcome = DefaultGroupWriter.setMainView(mediaKeys, owner: owner).outcome
        #expect(outcome == .heldInMemory(.blocked(message: message)))
        #expect(owner.document.mainView == mediaKeys, "the main view is kept in memory")
        #expect(store.reads == 0, "no read at the start and none since")
        #expect(store.writes == 0)
    }

    /// Input: the hand-edited file, which holds "My Keys" as the name of the function-keys group, an item no prebuilt
    /// group has, and the unknown keys `note` and `shadow`, then `setMainView(mediaKeys)`. Expected: `.written`, and
    /// the
    /// written file holds the hand-edited group, both unknown keys and the main view. Why: the owner writes the
    /// document
    /// it holds, so every key it kept and every group of the file goes back out with the change.
    @Test("a main view keeps a hand-edited group and the kept keys of its file")
    func aMainViewKeepsAHandEditedGroupAndTheKeptKeys() throws {
        let bytes = try OwnerFixtures.handEditedFile()
        let startup = OwnerFixtures.startup(on: bytes)
        let files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let owner = OwnerFixtures.owner(startup: startup, access: files)
        let outcome = DefaultGroupWriter.setMainView(mediaKeys, owner: owner).outcome
        #expect(outcome == .written)
        let written = try #require(files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.kept == OwnerFixtures.keptKeys, "both unknown keys are written back")
        #expect(reread.config.groups == OwnerFixtures.handEditedGroups, "the hand-edited group survives")
        #expect(reread.config.groups.first?.name == "My Keys", "the hand-edited name is kept")
        let saved = try #require(reread.config.items(for: functionKeys))
        #expect(saved.first == OwnerFixtures.customItem, "the custom item is still on that group")
        #expect(reread.config.mainView == mediaKeys, "the main view is in the file")
    }

    /// Input: a clean file, one subscriber and one main view. Expected: `.written`, exactly one event for that
    /// subscriber, and the event's document the one that holds the main view. Why: a main view is one write that
    /// reached
    /// the file, so it is news once.
    @Test("a main view tells a subscriber once")
    func aMainViewTellsASubscriberOnce() throws {
        let run = try CleanRun()
        let log = WriteLog()
        run.owner.subscribe(log.handler("Settings"))
        #expect(DefaultGroupWriter.setMainView(mediaKeys, owner: run.owner).outcome == .written)
        let events = log.events(of: "Settings")
        #expect(events.count == 1, "one write is one event")
        #expect(events.first?.document.mainView == mediaKeys)
        #expect(events.first?.data == run.files.files.files[OwnerFixtures.fileURL], "the written bytes")
    }

    /// Input: a clean file, one main view and then a `GroupModeState` that selects, shows and holds fn across the two
    /// groups. Expected: still exactly one write, the file still holding the main view and the owner's `mainView` still
    /// the group set. Why: the state has no link to the owner, so nothing but the main view writes: walking to another
    /// group is a temporary view and never a change of the config.
    @Test("walking the groups never writes a temporary view")
    func walkingTheGroupsNeverWritesATemporaryView() throws {
        let run = try CleanRun()
        #expect(DefaultGroupWriter.setMainView(mediaKeys, owner: run.owner).outcome == .written)
        let groups = run.owner.document.groups.map(\.id)
        var state = GroupModeState(selected: mediaKeys)
        state.select(functionKeys)
        state.show(functionKeys, in: groups, choice: .nextGroup)
        state.setFnHeld(true)
        #expect(
            state.visible(in: groups, choice: .nextGroup) == mediaKeys,
            "fn shows the group after the one on screen")
        state.setFnHeld(false)
        #expect(state.selected == functionKeys, "the walk never moved the main view")
        #expect(state.isTemporary(main: mediaKeys, in: groups), "the bar is on a temporary view")
        #expect(run.files.writes == 1, "the walk wrote nothing")
        #expect(run.owner.document.mainView == mediaKeys, "the main view is still the one set")
    }

    /// Input: take-over on with no main view, and `setMainView(mediaKeys)`, which is what a pin in front of an app with
    /// no
    /// buttons of its own sets. Expected: `.written`, take-over still on, the main view media keys, and the Secondary
    /// Group untouched. Why: under App Group the main view is the Secondary Group, so a pin of the whole bar changes
    /// that
    /// alone, and apps with buttons of their own keep their app view (`BarViews`).
    @Test("a whole-bar pin under App Group changes only the Secondary Group and keeps App Group")
    func aWholeBarPinUnderAppGroupChangesOnlyTheSecondaryGroup() throws {
        let run = try CleanRun(viewFields(mainView: nil, takeOver: true))
        #expect(DefaultGroupWriter.setMainView(mediaKeys, owner: run.owner).outcome == .written)
        #expect(run.owner.document.appViewsTakeOver == true, "App Group stays on")
        #expect(run.owner.document.mainView == mediaKeys, "the Secondary Group is the main view")
        #expect(run.owner.document.secondaryGroup == nil, "no secondary is stored under App Group")
        let bar = BarViews(document: run.owner.document, frontBundleID: chromeID)
        #expect(bar.main == .appView, "Chrome keeps its own app view")
    }
}
