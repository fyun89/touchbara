/// Who holds the editing of the config file, as the rule the Settings Functions tab and Edit Bar share. Both of them
/// edit the same file, so they must never edit at once: this lock says which one has the file now, what the tab
/// shows while it holds it, and how the state answers an event. Pure logic only: no file, no window
/// and no clock, so the whole rule is a function of a state and an event.
public enum SessionLock: Equatable, Sendable {
    /// The tab holds no session: it is not shown, or no session is loaded.
    case free
    /// The tab holds a loaded session with no changes.
    case tabClean
    /// The tab holds a session with unsaved changes.
    case tabDirty
    /// Edit Bar is editing.
    case editBar

    /// What happened to the tab or to Edit Bar, the events this rule reacts to.
    public enum Event: Equatable, Sendable {
        /// The Functions tab appeared.
        case tabShown
        /// The Functions tab was left or the window closed, after any changes were resolved.
        case tabHidden
        /// The tab's draft now has (true) or no longer has (false) unsaved changes.
        case draftChanged(isDirty: Bool)
        /// Edit Bar started editing.
        case editBarStarted
        /// Edit Bar ended editing.
        case editBarEnded
    }

    /// What the tab must do after an event. The tab performs the action and nothing more: the lock decides when.
    public enum TabAction: Equatable, Sendable {
        /// Nothing to do.
        case none
        /// Load a session from the file now.
        case load
        /// Edit Bar ended: reload the session from the file if the tab is shown, and drop the session it holds if not.
        case reload
        /// Dim the lists and show the read-only line. The session the tab holds is kept, and one is loaded only when
        /// it holds none.
        case goReadOnly
    }

    /// The answer of the rule: the lock after the event and the one thing the tab must do about it.
    public struct Step: Equatable, Sendable {
        /// The lock after the event.
        public let lock: SessionLock
        /// What the tab must do now.
        public let tabAction: TabAction

        /// Makes a step from the lock and the tab action it answers with.
        public init(lock: SessionLock, tabAction: TabAction) {
            self.lock = lock
            self.tabAction = tabAction
        }
    }

    /// The label of the tab's button that ends Edit Bar. It stays "Done Editing" because the tab has its
    /// own Save button, so the greyed-out line must not show a second Save; the status menu and the
    /// popup say Save for the same action.
    public static let doneEditingTitle = "Done Editing"

    /// True when Edit Bar may take the file over: with no session at all, or with a session that has no changes,
    /// since then the tab has no work of its own to lose. A dirty draft or an editing bar is refused.
    public var allowsEditBar: Bool {
        switch self {
        case .free, .tabClean:
            return true
        case .tabDirty, .editBar:
            return false
        }
    }

    /// The reason a dirty tab gives, with no prefix of its own: the status menu adds "Edit: " to an edit
    /// notice itself, so a prefix here would show twice. nil in every other state, since a menu item that is
    /// enabled needs no reason and a line that explains nothing is noise.
    public var editBarNotice: String? {
        switch self {
        case .tabDirty:
            return "Finish or revert the changes in Settings first."
        case .free, .tabClean, .editBar:
            return nil
        }
    }

    /// True only while Edit Bar holds the file. A tab with no session, or with a clean or dirty draft, edits the file
    /// itself, so its lists stay live.
    public var tabIsReadOnly: Bool {
        self == .editBar
    }

    /// The one line the read-only tab shows, nil in every other state, so that the user knows why the lists are
    /// dimmed.
    public var tabReadOnlyLine: String? {
        guard self == .editBar else { return nil }
        return "Greyed out because Edit Bar is open."
    }

    /// The answer to `event`: the lock the event moves this state to, and the one thing the tab must do about it.
    /// Each state answers on its own, so a state that does not hold the file stays where it is and a refused Edit Bar
    /// start leaves a dirty draft alone.
    public func after(_ event: Event) -> Step {
        switch self {
        case .free:
            return afterFromFree(event)
        case .tabClean:
            return afterFromTabClean(event)
        case .tabDirty:
            return afterFromTabDirty(event)
        case .editBar:
            return afterFromEditBar(event)
        }
    }

    /// From `.free`: the tab shown takes a session and loads it now, and the bar takes the file with the tab still
    /// holding nothing. Every other event leaves a tab with no session as it is.
    private func afterFromFree(_ event: Event) -> Step {
        switch event {
        case .tabShown:
            return Step(lock: .tabClean, tabAction: .load)
        case .editBarStarted:
            return Step(lock: .editBar, tabAction: .none)
        case .tabHidden, .draftChanged, .editBarEnded:
            return Step(lock: .free, tabAction: .none)
        }
    }

    /// From `.tabClean`: the shown tab keeps its clean session, and Edit Bar taking the file makes the tab read-only,
    /// since a clean draft has nothing to lose. A draft that changes state stays with the tab.
    private func afterFromTabClean(_ event: Event) -> Step {
        switch event {
        case .tabHidden:
            return Step(lock: .free, tabAction: .none)
        case .editBarStarted:
            return Step(lock: .editBar, tabAction: .goReadOnly)
        case .draftChanged(let isDirty):
            return Step(lock: isDirty ? SessionLock.tabDirty : SessionLock.tabClean, tabAction: .none)
        case .tabShown, .editBarEnded:
            return Step(lock: .tabClean, tabAction: .none)
        }
    }

    /// From `.tabDirty`: the tab keeps its draft through every event, so a dirty draft survives the tab being hidden
    /// until the sheet resolves it. Edit Bar is refused here, because the bar would start over unsaved changes.
    private func afterFromTabDirty(_ event: Event) -> Step {
        switch event {
        case .draftChanged(let isDirty):
            let next = isDirty ? SessionLock.tabDirty : SessionLock.tabClean
            return Step(lock: next, tabAction: .none)
        case .tabShown, .tabHidden, .editBarStarted, .editBarEnded:
            return Step(lock: .tabDirty, tabAction: .none)
        }
    }

    /// From `.editBar`: the bar holds the file, so the tab shows its lists read-only, with the session it holds, and
    /// takes no draft state. When the bar ends, the tab drops to `.free` and reloads the file, so it never shows the
    /// session it had before the bar wrote.
    private func afterFromEditBar(_ event: Event) -> Step {
        switch event {
        case .editBarEnded:
            return Step(lock: .free, tabAction: .reload)
        case .tabShown:
            return Step(lock: .editBar, tabAction: .goReadOnly)
        case .tabHidden, .draftChanged, .editBarStarted:
            return Step(lock: .editBar, tabAction: .none)
        }
    }
}
