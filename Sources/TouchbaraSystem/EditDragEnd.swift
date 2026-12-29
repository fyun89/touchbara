import TouchbaraCore

/// What a drag leaves in the draft and in the popup when it ends. Pure. A drop that landed keeps its result, a swap
/// included. Anything else, a refused drop, a drag that left the bar, or a drag that never reported its end, puts back
/// the draft from before the drag.
public enum EditDragEnd {
    public static func draft(start: EditSession, landing: EditDropResult?) -> EditSession {
        switch landing {
        case .placed(let landed), .swapped(let landed, _):
            return landed
        case .refused, .none:
            return start
        }
    }

    /// The refusal note the popup shows once a drag is over. Only a drop the bar refused has one, so it keeps the
    /// reason. A drop that landed, a drop that swapped a tile for a drawn button, a drag that left the bar, and a drag
    /// that ended with no drop have none: the note a hover showed over the bar is cleared.
    public static func note(afterLanding landing: EditDropResult?) -> String? {
        guard let landing, case .refused(let reason) = landing else {
            return nil
        }
        return EditRefusalNote.text(for: reason)
    }
}
