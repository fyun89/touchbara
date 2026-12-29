import Foundation

/// What the System layer read about a script file. A draw leaves `contentHash` nil: only a press, or
/// Add or OK, computes the hash.
public struct ScriptFileFacts: Equatable, Sendable {
    /// Whether anything is at the path.
    public var exists: Bool
    /// Whether this user may run the file: its executable bit is set.
    public var isExecutable: Bool
    /// The size in bytes.
    public var size: Int64
    /// The modification time.
    public var modificationDate: Date
    /// The first line without its line break, or nil when it cannot be read. Only the `#!` check reads it.
    public var firstLine: String?
    /// The lowercase SHA-256 of the contents in hexadecimal, present only when a press or Add or OK computed it.
    public var contentHash: String?
    /// The path the contents were read from after symbolic links are followed, or nil when the facts were not read
    /// from a path. The AppleScript name check looks at it too, so a link cannot hide an AppleScript file.
    public var resolvedPath: String?

    public init(
        exists: Bool, isExecutable: Bool, size: Int64, modificationDate: Date, firstLine: String?,
        contentHash: String?, resolvedPath: String? = nil
    ) {
        self.exists = exists
        self.isExecutable = isExecutable
        self.size = size
        self.modificationDate = modificationDate
        self.firstLine = firstLine
        self.contentHash = contentHash
        self.resolvedPath = resolvedPath
    }
}
