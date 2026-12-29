import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The action the Functions tab draft performs when the lock moves. `follow(_:fallbackGroup:barWidth:)`
/// takes the step that the lock's own rule gives (`SessionLock.draftStep(after:holdsSession:tabShown:)`),
/// so each test runs the step the app runs. The fake files and the draft come from the group tests
/// (`GroupFixture`, `GroupDraftFiles`). Each test states its input, what it expects and why.
@Suite("Functions tab draft: the action of each lock step")
struct FunctionsDraftLockStepTests {
    /// Input: a draft that holds the media keys group, which is the group the tab kept, while the bar shows
    /// the function keys group, and Edit Bar ends with the tab on screen, so the step reloads the file.
    /// Expected: the draft shows the function keys group, which is the bar's, and it is thawed and clean.
    /// Why: the reload reads the file from scratch, and the group it shows is the one the bar shows, not the
    /// one the tab kept before Edit Bar.
    @Test("a shown tab that reloads when Edit Bar ends shows the bar's group, not the one it kept")
    func aShownReloadShowsTheBarsGroup() throws {
        let (_, draft) = try GroupFixture.opened()
        #expect(draft.showGroup(GroupFixture.mediaKeys), "the tab kept the media keys group")
        draft.setFrozen(true)
        let step = SessionLock.editBar.draftStep(after: .editBarEnded, holdsSession: true, tabShown: true)
        draft.follow(step, fallbackGroup: GroupFixture.functionKeys, barWidth: GroupFixture.wideBar)
        #expect(draft.shownGroup == GroupFixture.functionKeys, "the reload shows the bar's group")
        #expect(!draft.isFrozen, "the reloaded draft is thawed")
        #expect(!draft.isDirty, "the reloaded draft is clean")
    }

    /// Input: a frozen draft that holds a session, and Edit Bar ends while the tab is off screen, so the step
    /// only drops the session. Expected: the draft holds no session, it is thawed, and nothing is written.
    /// Why: a tab that is not shown has nothing to draw, so it drops what it held and reads the file again
    /// when it is shown.
    @Test("a hidden tab that reloads when Edit Bar ends drops its session and loads nothing")
    func aHiddenReloadDropsTheSession() throws {
        let (files, draft) = try GroupFixture.opened()
        draft.setFrozen(true)
        let step = SessionLock.editBar.draftStep(after: .editBarEnded, holdsSession: true, tabShown: false)
        draft.follow(step, fallbackGroup: GroupFixture.functionKeys, barWidth: GroupFixture.wideBar)
        #expect(draft.session == nil, "the session is dropped and nothing is loaded")
        #expect(!draft.isFrozen, "the draft is thawed")
        #expect(files.writes.isEmpty, "nothing is written")
    }

    /// Input: a draft with an edit of its own (Hide on Esc), then Edit Bar starts while the tab holds the
    /// session. Expected: the session is the one the edit left, unchanged, and it is greyed: frozen, not
    /// dirty, with nothing written. Why: a tab that holds a session keeps it, so its lists stay as they
    /// were, and it loads one only when it holds none.
    @Test("a read-only tab keeps the session it holds, edits and all, and is frozen")
    func aReadOnlyTabKeepsItsSession() throws {
        let (files, draft) = try GroupFixture.opened()
        #expect(draft.hide("esc"), "the tab holds an edit of its own")
        let held = draft.session
        let step = SessionLock.tabClean.draftStep(after: .editBarStarted, holdsSession: true, tabShown: true)
        draft.follow(step, fallbackGroup: GroupFixture.mediaKeys, barWidth: GroupFixture.wideBar)
        #expect(draft.session == held, "the held session is kept as it was")
        #expect(draft.isFrozen, "the kept session is greyed")
        #expect(!draft.isDirty, "a frozen draft is not dirty")
        #expect(files.writes.isEmpty, "nothing is written")
    }

    /// Input: a tab first shown while Edit Bar holds the file, so it holds no session, and the bar shows the
    /// media keys group. Expected: the step loads the file on the bar's group, and the draft is frozen,
    /// clean, with nothing written. Why: a read-only tab with no session loads one so that its lists have
    /// something to show, and reading the file writes nothing.
    @Test("a read-only tab that holds no session loads one on the bar's group, and is frozen")
    func aReadOnlyTabWithNoSessionLoadsTheBarsGroup() throws {
        let files = GroupDraftFiles(files: [GroupFixture.file: try ConfigDocument.defaults.encoded()])
        let draft = GroupFixture.makeDraft(files)
        let step = SessionLock.editBar.draftStep(after: .tabShown, holdsSession: false, tabShown: true)
        draft.follow(step, fallbackGroup: GroupFixture.mediaKeys, barWidth: GroupFixture.wideBar)
        #expect(draft.session != nil, "a session is loaded")
        #expect(draft.shownGroup == GroupFixture.mediaKeys, "the load shows the bar's group")
        #expect(draft.isFrozen, "the loaded session is greyed")
        #expect(!draft.isDirty, "a frozen draft is not dirty")
        #expect(files.writes.isEmpty, "reading the file writes nothing")
    }

    /// Input: a draft with no session, first shown while Edit Bar holds the file, and the step that loads
    /// it. Expected: the one change the step makes reaches the draft's change handler with the freeze
    /// already set. Why: the freeze is set before the action, so the lists drawn from that change are
    /// already the greyed ones.
    @Test("a freeze is set before a load, so the load already sees a frozen draft")
    func aFreezeIsSetBeforeALoad() throws {
        let files = GroupDraftFiles(files: [GroupFixture.file: try ConfigDocument.defaults.encoded()])
        let draft = GroupFixture.makeDraft(files)
        var frozenAtChange: [Bool] = []
        draft.onChange = { frozenAtChange.append(draft.isFrozen) }
        let step = SessionLock.editBar.draftStep(after: .tabShown, holdsSession: false, tabShown: true)
        draft.follow(step, fallbackGroup: GroupFixture.functionKeys, barWidth: GroupFixture.wideBar)
        #expect(frozenAtChange == [true], "the load's one change is seen while the draft is frozen")
    }

    /// Input: a frozen draft with a session, and Edit Bar ends with the tab on screen, so the step unloads
    /// the session and loads the file again. Expected: each of the two changes the step makes reaches the
    /// change handler already thawed. Why: the thaw comes before the unload and the load, so the reloaded
    /// session is live from its first change.
    @Test("a thaw is set before a reload, so its unload and its load both see a live draft")
    func aThawIsSetBeforeAReload() throws {
        let (_, draft) = try GroupFixture.opened()
        draft.setFrozen(true)
        var frozenAtChange: [Bool] = []
        draft.onChange = { frozenAtChange.append(draft.isFrozen) }
        let step = SessionLock.editBar.draftStep(after: .editBarEnded, holdsSession: true, tabShown: true)
        draft.follow(step, fallbackGroup: GroupFixture.functionKeys, barWidth: GroupFixture.wideBar)
        #expect(frozenAtChange == [false, false], "the unload and the load are both seen thawed")
    }
}
