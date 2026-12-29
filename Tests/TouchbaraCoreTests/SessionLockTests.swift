import Testing

@testable import TouchbaraCore

/// The lock that keeps the Functions tab and Edit Bar from editing the same config file at the same time: who holds
/// the editing, what the tab shows and what the status menu says, and how the lock answers each event.
@Suite("Session lock")
struct SessionLockTests {
    /// One cell of the transition table: the state the lock starts in and the event that arrive, with the lock and
    /// the tab action the rule must answer with.
    struct Cell: CustomStringConvertible {
        /// The state the lock starts in.
        let from: SessionLock
        /// The event that arrives.
        let event: SessionLock.Event
        /// The lock the rule must answer with.
        let lockAfter: SessionLock
        /// The tab action the rule must answer with.
        let actionAfter: SessionLock.TabAction

        /// The cell as text: the state it starts from, the event it takes, and the lock and tab action it must
        /// answer with. A failure message built from it names the cell of the table that failed.
        var description: String {
            let start = SessionLockTests.stateName(from)
            let arriving = SessionLockTests.eventName(event)
            let lock = SessionLockTests.stateName(lockAfter)
            let action = SessionLockTests.actionName(actionAfter)
            return "from \(start) on \(arriving): \(lock), \(action)"
        }
    }

    /// The state as the words a failure message uses. The enum carries no text of its own, so a message built from
    /// this names the row of the table that failed instead of printing an enum.
    static func stateName(_ lock: SessionLock) -> String {
        switch lock {
        case .free:
            return "free"
        case .tabClean:
            return "tabClean"
        case .tabDirty:
            return "tabDirty"
        case .editBar:
            return "editBar"
        }
    }

    /// The event as the words a failure message uses, with the flag of `draftChanged` so that a dirty draft and a
    /// clean one are told apart in the message.
    static func eventName(_ event: SessionLock.Event) -> String {
        switch event {
        case .tabShown:
            return "tabShown"
        case .tabHidden:
            return "tabHidden"
        case .draftChanged(let isDirty):
            return "draftChanged(isDirty: \(isDirty))"
        case .editBarStarted:
            return "editBarStarted"
        case .editBarEnded:
            return "editBarEnded"
        }
    }

    /// The tab action as the words a failure message uses.
    static func actionName(_ action: SessionLock.TabAction) -> String {
        switch action {
        case .none:
            return "none"
        case .load:
            return "load"
        case .reload:
            return "reload"
        case .goReadOnly:
            return "goReadOnly"
        }
    }

    /// Every cell of the transition table: the four states with the five events, and `draftChanged` with both
    /// `true` and `false`, so 24 cases. Fixed values only: the rule is a pure function of a state and an event, so
    /// no clock, no file and no window is involved.
    static let cells: [Cell] = [
        Cell(from: .free, event: .tabShown, lockAfter: .tabClean, actionAfter: .load),
        Cell(from: .free, event: .tabHidden, lockAfter: .free, actionAfter: .none),
        Cell(from: .free, event: .draftChanged(isDirty: true), lockAfter: .free, actionAfter: .none),
        Cell(from: .free, event: .draftChanged(isDirty: false), lockAfter: .free, actionAfter: .none),
        Cell(from: .free, event: .editBarStarted, lockAfter: .editBar, actionAfter: .none),
        Cell(from: .free, event: .editBarEnded, lockAfter: .free, actionAfter: .none),
        Cell(from: .tabClean, event: .tabShown, lockAfter: .tabClean, actionAfter: .none),
        Cell(from: .tabClean, event: .tabHidden, lockAfter: .free, actionAfter: .none),
        Cell(from: .tabClean, event: .draftChanged(isDirty: true), lockAfter: .tabDirty, actionAfter: .none),
        Cell(from: .tabClean, event: .draftChanged(isDirty: false), lockAfter: .tabClean, actionAfter: .none),
        Cell(from: .tabClean, event: .editBarStarted, lockAfter: .editBar, actionAfter: .goReadOnly),
        Cell(from: .tabClean, event: .editBarEnded, lockAfter: .tabClean, actionAfter: .none),
        Cell(from: .tabDirty, event: .tabShown, lockAfter: .tabDirty, actionAfter: .none),
        Cell(from: .tabDirty, event: .tabHidden, lockAfter: .tabDirty, actionAfter: .none),
        Cell(from: .tabDirty, event: .draftChanged(isDirty: true), lockAfter: .tabDirty, actionAfter: .none),
        Cell(from: .tabDirty, event: .draftChanged(isDirty: false), lockAfter: .tabClean, actionAfter: .none),
        Cell(from: .tabDirty, event: .editBarStarted, lockAfter: .tabDirty, actionAfter: .none),
        Cell(from: .tabDirty, event: .editBarEnded, lockAfter: .tabDirty, actionAfter: .none),
        Cell(from: .editBar, event: .tabShown, lockAfter: .editBar, actionAfter: .goReadOnly),
        Cell(from: .editBar, event: .tabHidden, lockAfter: .editBar, actionAfter: .none),
        Cell(from: .editBar, event: .draftChanged(isDirty: true), lockAfter: .editBar, actionAfter: .none),
        Cell(from: .editBar, event: .draftChanged(isDirty: false), lockAfter: .editBar, actionAfter: .none),
        Cell(from: .editBar, event: .editBarStarted, lockAfter: .editBar, actionAfter: .none),
        Cell(from: .editBar, event: .editBarEnded, lockAfter: .free, actionAfter: .reload)
    ]

    /// Input: every cell of the transition table above, one run per cell. Expected: the lock and the tab action
    /// each cell states. Why: the tab and Edit Bar must never edit the file at once, and every pair of a state with
    /// an event is a place that rule can break, so the whole table is checked rather than a few samples.
    @Test(
        "every state answers every event with the lock and the tab action of the table",
        arguments: SessionLockTests.cells)
    func everyCellOfTheTable(_ cell: Cell) {
        let step = cell.from.after(cell.event)
        #expect(step.lock == cell.lockAfter, "\(cell)")
        #expect(step.tabAction == cell.actionAfter, "\(cell)")
    }

    /// Input: a clean tab, then Edit Bar starting, then Edit Bar ending, then the tab shown again. Expected:
    /// `.editBar` with `.goReadOnly`, then `.free` with `.reload`, then `.tabClean` with `.load`. Why: the bar wrote
    /// the file while the tab held no changes, so nothing of the tab is lost by taking the new session; the tab
    /// reads the file again instead of showing the session it had before the bar.
    @Test("Edit Bar ends while the tab was clean: the tab reloads")
    func editBarEndingMakesACleanTabReload() {
        let started = SessionLock.tabClean.after(.editBarStarted)
        #expect(started.lock == .editBar, "a clean tab goes read-only when the bar starts")
        #expect(started.tabAction == .goReadOnly, "a clean tab goes read-only when the bar starts")
        let ended = SessionLock.editBar.after(.editBarEnded)
        #expect(ended.lock == .free, "the bar ending leaves the tab without a session")
        #expect(ended.tabAction == .reload, "the bar ending makes the tab read the file again")
        let shown = SessionLock.free.after(.tabShown)
        #expect(shown.lock == .tabClean, "the shown tab holds a loaded session")
        #expect(shown.tabAction == .load, "the shown tab loads its session now")
    }

    /// Input: `.free` and `.tabClean`, read as `allowsEditBar`. Expected: true for both. Why: the bar may take the
    /// file over when the tab holds nothing at all, or holds a session with no changes, because then the tab has no
    /// work of its own to lose.
    @Test("Edit Bar may start with no session or with a clean one")
    func editBarMayStartWithNoSessionOrACleanOne() {
        #expect(SessionLock.free.allowsEditBar)
        #expect(SessionLock.tabClean.allowsEditBar)
    }

    /// Input: `.tabDirty` and `.editBar`, read as `allowsEditBar`. Expected: false for both. Why: a dirty draft
    /// would be lost or edited twice if the bar started, and the bar is already editing, so both are refused and
    /// the menu item is disabled.
    @Test("Edit Bar is refused while the tab is dirty or the bar is already editing")
    func editBarIsRefusedWhileDirtyOrAlreadyEditing() {
        #expect(!SessionLock.tabDirty.allowsEditBar)
        #expect(!SessionLock.editBar.allowsEditBar)
    }

    /// Input: `.tabDirty`, read as `editBarNotice`. Expected: "Finish or revert the changes in Settings
    /// first.", with no "Edit: " prefix. Why: a disabled menu item still has to say why, and the status menu
    /// puts "Edit: " in front of an edit notice itself, so the notice carries no prefix of its own.
    @Test("a dirty tab gives the menu its reason without the Edit prefix, which the menu adds")
    func aDirtyTabGivesTheMenuItsReason() {
        #expect(SessionLock.tabDirty.editBarNotice == "Finish or revert the changes in Settings first.")
    }

    /// Input: the other three states, read as `editBarNotice`. Expected: nil for all three. Why: the menu item is
    /// enabled in those states, and a line that explains nothing is noise, so only the dirty state has a notice.
    @Test("the other three states give the menu no notice")
    func theOtherThreeStatesGiveTheMenuNoNotice() {
        #expect(SessionLock.free.editBarNotice == nil)
        #expect(SessionLock.tabClean.editBarNotice == nil)
        #expect(SessionLock.editBar.editBarNotice == nil)
    }

    /// Input: `.editBar`, read as `tabIsReadOnly` and `tabReadOnlyLine`. Expected: true, and "Greyed out because
    /// Edit Bar is open." Why: while the bar holds the file the tab must offer a second editor of nothing, and the
    /// user needs the line that says why the lists are dimmed.
    @Test("while Edit Bar is on the tab is read-only and shows its one line")
    func whileEditBarIsOnTheTabIsReadOnly() {
        #expect(SessionLock.editBar.tabIsReadOnly)
        #expect(SessionLock.editBar.tabReadOnlyLine == "Greyed out because Edit Bar is open.")
    }

    /// Input: the other three states, read as `tabIsReadOnly` and `tabReadOnlyLine`. Expected: false and nil for
    /// all three. Why: only the bar holds the file; a tab with no session or with a clean or dirty draft edits the
    /// file itself, so the lists stay live and no line explains a lock that is not there.
    @Test("the tab is read-only only while Edit Bar holds the file")
    func theTabIsReadOnlyOnlyWhileEditBarHoldsTheFile() {
        #expect(!SessionLock.free.tabIsReadOnly)
        #expect(!SessionLock.tabClean.tabIsReadOnly)
        #expect(!SessionLock.tabDirty.tabIsReadOnly)
        #expect(SessionLock.free.tabReadOnlyLine == nil)
        #expect(SessionLock.tabClean.tabReadOnlyLine == nil)
        #expect(SessionLock.tabDirty.tabReadOnlyLine == nil)
    }

    /// Input: `SessionLock.doneEditingTitle`. Expected: "Done Editing". Why: the read-only line carries the button
    /// that ends Edit Bar and keeps the title Done Editing; the status menu and the popup say Save for the same
    /// action, so the tab never shows two Save buttons beside its own Save.
    @Test("the button that ends Edit Bar is titled Done Editing")
    func theButtonThatEndsEditBarIsTitledDoneEditing() {
        #expect(SessionLock.doneEditingTitle == "Done Editing")
    }

    /// Input: the walk a user can make: the tab shown, the draft changed, Edit Bar asked for while the draft is
    /// dirty, the draft reverted, Edit Bar started, Edit Bar ended. Expected in order: `.tabClean` with `.load`,
    /// `.tabDirty`, still `.tabDirty` (refused), `.tabClean`, `.editBar` with `.goReadOnly`, `.free` with `.reload`.
    /// Why: one path through the whole rule, so a state that is right in the table but wrong in sequence still
    /// fails.
    @Test("a whole walk: shown, dirty, refused, clean, editing, done, and back to a load")
    func aWholeWalkFromFreeToReload() {
        let shown = SessionLock.free.after(.tabShown)
        #expect(shown.lock == .tabClean)
        #expect(shown.tabAction == .load)
        let dirty = shown.lock.after(.draftChanged(isDirty: true))
        #expect(dirty.lock == .tabDirty)
        #expect(dirty.tabAction == .none)
        let refused = dirty.lock.after(.editBarStarted)
        #expect(refused.lock == .tabDirty, "Edit Bar is refused while the draft is dirty")
        #expect(refused.tabAction == .none)
        let clean = refused.lock.after(.draftChanged(isDirty: false))
        #expect(clean.lock == .tabClean)
        #expect(clean.tabAction == .none)
        let editing = clean.lock.after(.editBarStarted)
        #expect(editing.lock == .editBar)
        #expect(editing.tabAction == .goReadOnly)
        let done = editing.lock.after(.editBarEnded)
        #expect(done.lock == .free)
        #expect(done.tabAction == .reload)
    }
}
