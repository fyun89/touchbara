import TouchbaraCore

/// The app tab's reads of edit mode: which entry the open session came from, what the popup shows for
/// it, the refusal of a save the user asked for, and the view the bar shows once the edit ends. Each answer comes
/// from Core, so this extension only reads the session and the entry Edit Bar opened. The state changes stay in
/// EditModeController.swift.
extension EditModeController {
    /// The entry the open session was started from. A session with no recorded entry shows the group it is on.
    ///
    /// - Parameter session: the open session.
    /// - Returns: the entry the session was started from.
    func entry(for session: EditSession) -> AppEditEntry {
        openedEntry ?? .group(session.layer)
    }

    /// What the popup shows for the open session: its line, its lock and the names of its tabs.
    ///
    /// - Parameter session: the open session.
    /// - Returns: the popup state for the entry the session was started from.
    func popupState(of session: EditSession) -> AppEditPopupState {
        AppEditPopup.state(for: entry(for: session), in: session)
    }

    /// The refusal of a save the user asked for (Done, the question's Save and quit's Save), or nil when the save may
    /// go on. A signal save is never asked this way.
    ///
    /// - Parameter session: the open session.
    /// - Returns: `tooManyGroups` when the save would write more groups than the limit, else nil.
    func refusalOfAskedSave(_ session: EditSession) -> GroupRefusal? {
        AppEditSave.refusal(of: session, isSignal: false)
    }

    /// The group the bar shows once the edit has ended, by `AppEditEntry.viewAfterLeaving`.
    ///
    /// - Parameters:
    ///   - exit: how the edit ended, saved or discarded.
    ///   - session: the session that ended.
    ///   - appTabWritten: true when the app tab's copy reached the saved file.
    /// - Returns: the group the bar shows, or `GroupID.appView` for the app's built-in view.
    func viewAfterLeaving(
        _ exit: AppEditExit, of session: EditSession, appTabWritten: Bool
    ) -> GroupID {
        entry(for: session).viewAfterLeaving(
            exit, openTab: session.layer, appTabID: session.appTabID, appTabWritten: appTabWritten)
    }
}
