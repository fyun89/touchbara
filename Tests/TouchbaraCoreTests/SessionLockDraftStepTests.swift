import Testing

@testable import TouchbaraCore

/// What the Functions tab draft does at each step of the lock: the lock the step ends in (which says whether the draft
/// is frozen), and the one thing the draft must do (nothing, load, unload, or unload then load). The answer depends on
/// the state the lock is in, the event, whether the tab holds a session, and whether the tab is shown, so the table
/// covers every combination of those.
@Suite("Session lock: what the draft does at each step")
struct SessionLockDraftStepTests {
    /// One row of the table: the state the lock starts in, the event that arrives, whether the tab holds a session,
    /// whether the tab is shown, and the answer the step must give: the lock it ends in and the draft action.
    struct Cell: CustomStringConvertible {
        /// The state the lock starts in.
        let from: SessionLock
        /// The event that arrives.
        let event: SessionLock.Event
        /// True when the tab holds a session when the event arrives.
        let held: Bool
        /// True when the Functions tab is shown when the event arrives.
        let shown: Bool
        /// The lock the step ends in. The draft is frozen exactly when this is `.editBar`.
        let lock: SessionLock
        /// The one thing the draft must do after the event.
        let action: SessionLock.DraftAction

        /// Makes a row from the state and the event it starts with, then the session, the tab and the answer.
        init(
            _ from: SessionLock, _ event: SessionLock.Event, held: Bool, shown: Bool, lock: SessionLock,
            action: SessionLock.DraftAction
        ) {
            self.from = from
            self.event = event
            self.held = held
            self.shown = shown
            self.lock = lock
            self.action = action
        }

        /// The row as text: the state, the event, the session and the tab it arrives with, and the answer it must
        /// give. A failure message built from it names the row of the table that failed.
        var description: String {
            let start = SessionLockTests.stateName(from)
            let arriving = SessionLockTests.eventName(event)
            let session = held ? "a session held" : "no session held"
            let tab = shown ? "tab shown" : "tab not shown"
            let answer =
                "lock \(SessionLockTests.stateName(lock)), \(SessionLockDraftStepTests.actionName(action))"
            return "from \(start) on \(arriving), \(session), \(tab): \(answer)"
        }
    }

    /// The `draftChanged` event that says the draft has changes, as the rows name it.
    static let dirty = SessionLock.Event.draftChanged(isDirty: true)
    /// The `draftChanged` event that says the draft has no changes, as the rows name it.
    static let clean = SessionLock.Event.draftChanged(isDirty: false)

    /// The action as the words a failure message uses.
    static func actionName(_ action: SessionLock.DraftAction) -> String {
        switch action {
        case .nothing:
            return "nothing"
        case .load:
            return "load"
        case .unload:
            return "unload"
        case .unloadThenLoad:
            return "unload then load"
        }
    }

    /// The combination a row answers, as a key that two rows share only when they are the same combination.
    static func key(_ cell: Cell) -> String {
        let parts = [
            SessionLockTests.stateName(cell.from), SessionLockTests.eventName(cell.event),
            "\(cell.held)", "\(cell.shown)"
        ]
        return parts.joined(separator: " | ")
    }

    /// Every row of the table: the four states with the six events of the lock table, where `dirty` and `clean` are
    /// the two `draftChanged` events, each with a session held or not and the tab shown or not, so 96 rows. A row
    /// reads: the state, the event, held, shown, then the lock the step ends in and the draft action. Fixed values
    /// only: the step is a pure function of its inputs, so no clock, no file and no window is involved. Some rows
    /// pair inputs the controller never gives together, such as a tab that is not shown yet receives `tabShown`; the
    /// rule still answers them, and the table pins that answer.
    static let rows: [Cell] = [
        // From `.free`, which holds no session. A shown tab takes its session and loads it.
        Cell(.free, .tabShown, held: false, shown: false, lock: .tabClean, action: .load),
        Cell(.free, .tabShown, held: false, shown: true, lock: .tabClean, action: .load),
        Cell(.free, .tabShown, held: true, shown: false, lock: .tabClean, action: .load),
        Cell(.free, .tabShown, held: true, shown: true, lock: .tabClean, action: .load),
        Cell(.free, .tabHidden, held: false, shown: false, lock: .free, action: .nothing),
        Cell(.free, .tabHidden, held: false, shown: true, lock: .free, action: .nothing),
        Cell(.free, .tabHidden, held: true, shown: false, lock: .free, action: .nothing),
        Cell(.free, .tabHidden, held: true, shown: true, lock: .free, action: .nothing),
        Cell(.free, dirty, held: false, shown: false, lock: .free, action: .nothing),
        Cell(.free, dirty, held: false, shown: true, lock: .free, action: .nothing),
        Cell(.free, dirty, held: true, shown: false, lock: .free, action: .nothing),
        Cell(.free, dirty, held: true, shown: true, lock: .free, action: .nothing),
        Cell(.free, clean, held: false, shown: false, lock: .free, action: .nothing),
        Cell(.free, clean, held: false, shown: true, lock: .free, action: .nothing),
        Cell(.free, clean, held: true, shown: false, lock: .free, action: .nothing),
        Cell(.free, clean, held: true, shown: true, lock: .free, action: .nothing),
        Cell(.free, .editBarStarted, held: false, shown: false, lock: .editBar, action: .nothing),
        Cell(.free, .editBarStarted, held: false, shown: true, lock: .editBar, action: .nothing),
        Cell(.free, .editBarStarted, held: true, shown: false, lock: .editBar, action: .nothing),
        Cell(.free, .editBarStarted, held: true, shown: true, lock: .editBar, action: .nothing),
        Cell(.free, .editBarEnded, held: false, shown: false, lock: .free, action: .nothing),
        Cell(.free, .editBarEnded, held: false, shown: true, lock: .free, action: .nothing),
        Cell(.free, .editBarEnded, held: true, shown: false, lock: .free, action: .nothing),
        Cell(.free, .editBarEnded, held: true, shown: true, lock: .free, action: .nothing),
        // From `.tabClean`: a clean session the tab keeps while it is shown.
        Cell(.tabClean, .tabShown, held: false, shown: false, lock: .tabClean, action: .nothing),
        Cell(.tabClean, .tabShown, held: false, shown: true, lock: .tabClean, action: .nothing),
        Cell(.tabClean, .tabShown, held: true, shown: false, lock: .tabClean, action: .nothing),
        Cell(.tabClean, .tabShown, held: true, shown: true, lock: .tabClean, action: .nothing),
        Cell(.tabClean, .tabHidden, held: false, shown: false, lock: .free, action: .nothing),
        Cell(.tabClean, .tabHidden, held: false, shown: true, lock: .free, action: .nothing),
        Cell(.tabClean, .tabHidden, held: true, shown: false, lock: .free, action: .nothing),
        Cell(.tabClean, .tabHidden, held: true, shown: true, lock: .free, action: .nothing),
        Cell(.tabClean, dirty, held: false, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabClean, dirty, held: false, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabClean, dirty, held: true, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabClean, dirty, held: true, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabClean, clean, held: false, shown: false, lock: .tabClean, action: .nothing),
        Cell(.tabClean, clean, held: false, shown: true, lock: .tabClean, action: .nothing),
        Cell(.tabClean, clean, held: true, shown: false, lock: .tabClean, action: .nothing),
        Cell(.tabClean, clean, held: true, shown: true, lock: .tabClean, action: .nothing),
        Cell(.tabClean, .editBarStarted, held: false, shown: false, lock: .editBar, action: .load),
        Cell(.tabClean, .editBarStarted, held: false, shown: true, lock: .editBar, action: .load),
        Cell(.tabClean, .editBarStarted, held: true, shown: false, lock: .editBar, action: .nothing),
        Cell(.tabClean, .editBarStarted, held: true, shown: true, lock: .editBar, action: .nothing),
        Cell(.tabClean, .editBarEnded, held: false, shown: false, lock: .tabClean, action: .nothing),
        Cell(.tabClean, .editBarEnded, held: false, shown: true, lock: .tabClean, action: .nothing),
        Cell(.tabClean, .editBarEnded, held: true, shown: false, lock: .tabClean, action: .nothing),
        Cell(.tabClean, .editBarEnded, held: true, shown: true, lock: .tabClean, action: .nothing),
        // From `.tabDirty`: a draft with changes, which the tab keeps through every event.
        Cell(.tabDirty, .tabShown, held: false, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .tabShown, held: false, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .tabShown, held: true, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .tabShown, held: true, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .tabHidden, held: false, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .tabHidden, held: false, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .tabHidden, held: true, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .tabHidden, held: true, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, dirty, held: false, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, dirty, held: false, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, dirty, held: true, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, dirty, held: true, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, clean, held: false, shown: false, lock: .tabClean, action: .nothing),
        Cell(.tabDirty, clean, held: false, shown: true, lock: .tabClean, action: .nothing),
        Cell(.tabDirty, clean, held: true, shown: false, lock: .tabClean, action: .nothing),
        Cell(.tabDirty, clean, held: true, shown: true, lock: .tabClean, action: .nothing),
        Cell(.tabDirty, .editBarStarted, held: false, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .editBarStarted, held: false, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .editBarStarted, held: true, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .editBarStarted, held: true, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .editBarEnded, held: false, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .editBarEnded, held: false, shown: true, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .editBarEnded, held: true, shown: false, lock: .tabDirty, action: .nothing),
        Cell(.tabDirty, .editBarEnded, held: true, shown: true, lock: .tabDirty, action: .nothing),
        // From `.editBar`: the bar holds the file, so the draft is frozen until the bar ends.
        Cell(.editBar, .tabShown, held: false, shown: false, lock: .editBar, action: .load),
        Cell(.editBar, .tabShown, held: false, shown: true, lock: .editBar, action: .load),
        Cell(.editBar, .tabShown, held: true, shown: false, lock: .editBar, action: .nothing),
        Cell(.editBar, .tabShown, held: true, shown: true, lock: .editBar, action: .nothing),
        Cell(.editBar, .tabHidden, held: false, shown: false, lock: .editBar, action: .nothing),
        Cell(.editBar, .tabHidden, held: false, shown: true, lock: .editBar, action: .nothing),
        Cell(.editBar, .tabHidden, held: true, shown: false, lock: .editBar, action: .nothing),
        Cell(.editBar, .tabHidden, held: true, shown: true, lock: .editBar, action: .nothing),
        Cell(.editBar, dirty, held: false, shown: false, lock: .editBar, action: .nothing),
        Cell(.editBar, dirty, held: false, shown: true, lock: .editBar, action: .nothing),
        Cell(.editBar, dirty, held: true, shown: false, lock: .editBar, action: .nothing),
        Cell(.editBar, dirty, held: true, shown: true, lock: .editBar, action: .nothing),
        Cell(.editBar, clean, held: false, shown: false, lock: .editBar, action: .nothing),
        Cell(.editBar, clean, held: false, shown: true, lock: .editBar, action: .nothing),
        Cell(.editBar, clean, held: true, shown: false, lock: .editBar, action: .nothing),
        Cell(.editBar, clean, held: true, shown: true, lock: .editBar, action: .nothing),
        Cell(.editBar, .editBarStarted, held: false, shown: false, lock: .editBar, action: .nothing),
        Cell(.editBar, .editBarStarted, held: false, shown: true, lock: .editBar, action: .nothing),
        Cell(.editBar, .editBarStarted, held: true, shown: false, lock: .editBar, action: .nothing),
        Cell(.editBar, .editBarStarted, held: true, shown: true, lock: .editBar, action: .nothing),
        // Edit Bar ends: the draft is no longer frozen. A hidden tab drops its session. A shown tab unloads, loads the
        // bar's group again, and holds it as a clean session.
        Cell(.editBar, .editBarEnded, held: false, shown: false, lock: .free, action: .unload),
        Cell(.editBar, .editBarEnded, held: false, shown: true, lock: .tabClean, action: .unloadThenLoad),
        Cell(.editBar, .editBarEnded, held: true, shown: false, lock: .free, action: .unload),
        Cell(.editBar, .editBarEnded, held: true, shown: true, lock: .tabClean, action: .unloadThenLoad)
    ]

    /// Input: each row of the table, one run per row, with the state, the event, whether a session is held and whether
    /// the tab is shown. Expected: the step ends in the row's lock and does the row's action, and the draft is frozen
    /// exactly when that lock is `.editBar`. Why: the draft must be frozen exactly while Edit Bar holds the file, and
    /// must do the one thing the lock needs at each step, in every combination the controller can meet.
    @Test(
        "every state, event, session and tab combination gives the draft step of the table",
        arguments: SessionLockDraftStepTests.rows)
    func everyRowOfTheDraftTable(_ cell: Cell) {
        let step = cell.from.draftStep(after: cell.event, holdsSession: cell.held, tabShown: cell.shown)
        #expect(step.lock == cell.lock, "\(cell)")
        #expect(step.frozen == (cell.lock == .editBar), "\(cell)")
        #expect(step.action == cell.action, "\(cell)")
    }

    /// Input: the rows of the table, keyed by state, event, session and tab. Expected: 96 rows, each combination once.
    /// Why: a table that drops or repeats a combination would pass every row it holds while leaving a case unchecked,
    /// so the table itself is checked to be whole.
    @Test("the table holds every combination of state, event, session and tab once")
    func theTableHoldsEveryCombinationOnce() {
        let keys = Set(SessionLockDraftStepTests.rows.map(SessionLockDraftStepTests.key))
        #expect(SessionLockDraftStepTests.rows.count == 4 * 6 * 2 * 2)
        #expect(keys.count == SessionLockDraftStepTests.rows.count)
    }

    /// Input: Edit Bar ends while the Functions tab is shown and holds a session, the one reload the lock asks of a
    /// tab on screen. Expected: the tab ends `.tabClean`, the draft is not frozen, and the action is `.unloadThenLoad`.
    /// Why: a draft that still holds its session keeps the group it showed, so loading it again would show the group
    /// from before Edit Bar, not the bar's group. The unload first lets the load take the bar's group, and the tab
    /// reads the file again and holds it as a clean session.
    @Test("a shown tab that reloads after Edit Bar ends unloads its draft, then loads it again")
    func aShownTabReloadsByUnloadingThenLoading() {
        let step = SessionLock.editBar.draftStep(after: .editBarEnded, holdsSession: true, tabShown: true)
        #expect(step.lock == .tabClean, "the tab holds the session it loads")
        #expect(!step.frozen)
        #expect(step.action == .unloadThenLoad, "the tab shows the bar's group again")
    }
}
