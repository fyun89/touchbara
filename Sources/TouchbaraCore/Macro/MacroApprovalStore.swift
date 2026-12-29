/// Where the approved digest of each macro button is kept, by button id. The Core rule reads and writes it through this
/// protocol. The System layer keeps the digests in the preferences, never the text they cover.
public protocol MacroApprovalStore: AnyObject {
    /// The digest the user last approved for the button, or nil when no approval is recorded.
    func approvedDigest(forButtonID buttonID: String) -> String?

    /// Records `digest` as the approval of the button, or clears the approval when `digest` is nil.
    func setApprovedDigest(_ digest: String?, forButtonID buttonID: String)
}
