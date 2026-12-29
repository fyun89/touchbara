/// What Esc does in edit mode.
public enum EditEscapeAction: Equatable, Sendable {
    /// Leave edit mode at once, because there is nothing to save.
    case leave
    /// Open the question about saving: Save, Discard or Keep editing.
    case askToSave
    /// Close the question and stay in edit mode.
    case closeQuestion
}

/// Esc leaves at once when the draft has no changes. With changes it asks, and a second Esc closes the question.
public enum EditEscapeRule {
    public static func action(isDirty: Bool, isAskingToSave: Bool) -> EditEscapeAction {
        guard isDirty else { return .leave }
        return isAskingToSave ? .closeQuestion : .askToSave
    }
}
