/// Which macro actions wait for the user's approval, and whether a stored approval still covers an action as it is
/// now. A Type Text action that presses Return, and every Run Steps action, runs only after an approval. Any other
/// action runs without one. Pure.
public enum MacroApprovalRule {
    /// True for a Type Text action that presses Return, and for every Run Steps action.
    public static func needsApproval(_ action: BarAction) -> Bool {
        switch action {
        case .typeText(_, let pressReturn):
            return pressReturn
        case .steps:
            return true
        default:
            return false
        }
    }

    /// True when a press may run: the action needs no approval, or the digest the user approved is the digest of the
    /// action as it is now. A missing approval (nil) never matches.
    public static func allowsRun(_ action: BarAction, storedDigest: String?, currentDigest: String) -> Bool {
        guard needsApproval(action) else {
            return true
        }
        return storedDigest == currentDigest
    }
}
