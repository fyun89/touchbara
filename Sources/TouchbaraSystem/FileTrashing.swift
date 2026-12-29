import Foundation

/// Moves a file to the Trash. The picture sweep of a save takes its Trash through this protocol: the app
/// passes the system Trash, and a test passes a fake one.
public protocol FileTrashing {
    /// Moves the file at `url` to the Trash. Throws when the file cannot be moved there.
    func trashItem(at url: URL) throws
}

/// The Trash of the user, through `FileManager`.
public struct SystemFileTrashing: FileTrashing {
    public init() {}

    public func trashItem(at url: URL) throws {
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }
}
