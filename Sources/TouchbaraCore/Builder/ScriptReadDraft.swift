/// The Run Script draft that Add or OK reads its file for. The read runs in the
/// background, so the sheet may change while it runs. Add or OK approves the file and hands the
/// draft over only while the draft still holds the kind and the path it held at the press.
public struct ScriptReadDraft: Equatable, Sendable {
    /// The kind of the draft at the press.
    public let type: ButtonType
    /// The script path of the draft at the press, as the user chose it.
    public let path: String

    /// The kind and the path that `draft` holds at the press, which the read is taken for.
    public init(draft: ButtonDraft) {
        type = draft.type
        path = draft.scriptPath
    }

    /// True when `draft` still holds the kind and the path that were read. Its title, icon and other
    /// entries may change during the read, since only the kind and the file are approved.
    public func isHeld(by draft: ButtonDraft) -> Bool {
        draft.type == type && draft.scriptPath == path
    }
}
