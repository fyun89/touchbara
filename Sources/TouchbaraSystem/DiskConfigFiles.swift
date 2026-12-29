import Foundation
import TouchbaraCore

/// The config file on disk, for the edit mode's save rule. `read` returns nil only when the file does not exist. A file
/// that is there but cannot be read throws, so it is never taken for a missing file. `write` replaces the file
/// atomically and creates the folder above it when needed.
public struct DiskConfigFiles: ConfigFileAccess {
    public init() {}

    public func read(_ url: URL) throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }

    public func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
