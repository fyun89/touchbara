import Foundation

/// The approval that Add or OK records for one script path: the SHA-256 of the contents, and the size and
/// modification time the file had then. It is stored by path, so an approval never approves another path.
public struct ScriptApproval: Codable, Equatable, Sendable {
    /// The lowercase SHA-256 of the approved contents in hexadecimal.
    public let sha256: String
    /// The size in bytes when it was approved.
    public let size: Int64
    /// The modification time when it was approved.
    public let modificationDate: Date

    public init(sha256: String, size: Int64, modificationDate: Date) {
        self.sha256 = sha256
        self.size = size
        self.modificationDate = modificationDate
    }

    /// The approval for a file as a press or Add or OK just read it, or nil when none can be made. None is made for a
    /// draw (the facts carry no hash), for a file that is not there, for one that cannot run, or for one over the cap:
    /// a file is approved only in a state the bar could run it (fail closed).
    public init?(approving facts: ScriptFileFacts) {
        guard facts.exists, facts.isExecutable, facts.size <= ScriptRule.maximumCheckedSize,
            let hash = facts.contentHash
        else {
            return nil
        }
        self.init(sha256: hash, size: facts.size, modificationDate: facts.modificationDate)
    }
}
