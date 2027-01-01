/// The states of the Settings Dock row. The row offers "Change Dock" while the Dock is not set, dims the button while a
/// change runs, and shows the done caption once the Dock is hidden at the bottom.
public enum DockRowState: Equatable, Sendable {
    /// The Dock is not hidden at the bottom and no change is under way: the button is enabled.
    case notSet
    /// A change is under way: the button is dimmed and the spinner runs.
    case working
    /// The Dock is hidden at the bottom and no change is under way: the button is dimmed, with the done caption.
    case done

    /// The state for a Dock that is set or not, a change that is or is not under way, and whether the last change ended
    /// without taking while the Dock reads as set. A change under way takes precedence, because the Dock may already
    /// read as set before the read-back ends, and the row keeps its working state until the change ends. A change that
    /// did not take claims no success: the row shows the not-set state, the Failed state of the Settings row, so the
    /// button is enabled again and the user can try the change again.
    public static func of(isSet: Bool, isWorking: Bool, lastChangeFailed: Bool = false) -> DockRowState {
        if isWorking {
            return .working
        }
        return isSet && !lastChangeFailed ? .done : .notSet
    }

    /// Whether the row still shows the Failed state after a read of the Dock. A read that finds the Dock not
    /// set ends it, so a Dock set again later shows as done. A read that finds the Dock set keeps it: a change
    /// whose restart threw leaves the settings written, so the Dock reads as set while the change did not take.
    /// Only a change that takes ends the state, which the row records when the change ends.
    public static func failedAfterRead(_ failed: Bool, dockIsSet: Bool) -> Bool {
        failed && dockIsSet
    }
}
