/// The script switch and the script approvals, kept in local preferences and never in config.json.
/// The System layer keeps them in UserDefaults; the tests use an in-memory fake.
public protocol ScriptApprovalStore: AnyObject {
    /// The switch in Settings > Advanced. It is off until the user turns it on.
    var scriptButtonsEnabled: Bool { get set }

    /// The approval recorded for `path`, or nil when there is none.
    func approval(forPath path: String) -> ScriptApproval?

    /// Records `approval` for `path`, replacing any earlier one. Nil removes the record.
    func setApproval(_ approval: ScriptApproval?, forPath path: String)
}
