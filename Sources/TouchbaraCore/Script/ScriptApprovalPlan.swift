/// The approval Add or OK records for a script button: the path the user chose and the approval of the file
/// as it was read at that moment. Nothing else is written by Add or OK for a script.
public struct ScriptApprovalWrite: Equatable, Sendable {
    public let path: String
    public let approval: ScriptApproval

    public init(path: String, approval: ScriptApproval) {
        self.path = path
        self.approval = approval
    }
}

/// Decides what Add or OK records. Only a Run Script button records one, and only for a file the bar could
/// run once approved: the file-level refusals of `ScriptRule` must not apply, and the read must have hashed
/// the contents. The switch does not matter here, so a button saved while the switch is off is still approved.
public enum ScriptApprovalPlan {
    /// The write for `type` at `path` from `facts`, or nil when Add or OK records nothing for it.
    public static func write(
        for type: ButtonType, path: String, facts: ScriptFileFacts
    ) -> ScriptApprovalWrite? {
        guard type == .runScript, ScriptRule.fileRefusal(path: path, facts: facts) == nil else { return nil }
        guard let approval = ScriptApproval(approving: facts) else { return nil }
        return ScriptApprovalWrite(path: path, approval: approval)
    }
}
