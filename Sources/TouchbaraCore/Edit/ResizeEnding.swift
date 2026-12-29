/// How a resize drag ends, and the draft that the end leaves. Pure.
///
/// A release keeps the preview the drag showed on the draft. Every other end cancels the preview, and the draft goes
/// back to where the drag began, so a cancelled preview is never saved: the draft a cancel leaves is the draft the
/// user had before the press.
public enum ResizeEnding: Equatable, Sendable {
    /// The mouse came up after the resize: the preview stays on the draft.
    case released
    /// The resize was cancelled, by Esc, a change of group, a width change, Done, quit, the lid, an owner write, or an
    /// overlay that left the bar mid-press: the draft goes back to where the drag began.
    case cancelled

    /// The draft the drag leaves, for this ending.
    ///
    /// - Parameters:
    ///   - start: the draft as the drag began.
    ///   - preview: the draft the drag showed last.
    /// - Returns: `preview` when released, and `start` when cancelled.
    public func draft(start: EditSession, preview: EditSession) -> EditSession {
        switch self {
        case .released:
            return preview
        case .cancelled:
            return start
        }
    }
}
