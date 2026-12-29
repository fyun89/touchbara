import Foundation

/// What the config owner tells its subscribers after a write that reached the file. `previousData` is the
/// bytes of the write's own file, so an open edit session can tell whether the file it started from is still
/// the file that was replaced, and a change by another hand stays a change (`EditSession.rebase`).
public struct ConfigWriteEvent: Equatable, Sendable {
    /// The document the file now holds.
    public let document: ConfigDocument
    /// The bytes the file now holds.
    public let data: Data
    /// The bytes the file held before the write, or nil when there was no file.
    public let previousData: Data?

    /// A write event. `previousData` is nil when the owner created the file, since no bytes were there.
    public init(document: ConfigDocument, data: Data, previousData: Data?) {
        self.document = document
        self.data = data
        self.previousData = previousData
    }
}
