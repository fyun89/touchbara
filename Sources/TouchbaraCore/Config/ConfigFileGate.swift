import Foundation

/// Whether config.json may be read or written for the rest of the run.
public enum ConfigFileAccessState: Equatable, Sendable {
    /// Reads and writes reach the file.
    case open
    /// Reads and writes throw `ConfigFileAccessBlocked` with `message`, and the file is not touched.
    case blocked(message: String)
}

/// The error that a blocked read or write throws. `message` is the menu text that says why the file is not used.
public struct ConfigFileAccessBlocked: Error, Equatable, Sendable {
    /// The menu text that says why the file is not used.
    public let message: String

    /// Creates the error with the menu text that says why the file is not used.
    public init(message: String) {
        self.message = message
    }
}

/// Lets reads and writes of config.json through to `base` while the state is open, and throws
/// `ConfigFileAccessBlocked` once it is blocked. A blocked read throws instead of reporting "no file",
/// so a save cannot create the file over one that was never read.
public struct GatedConfigFiles: ConfigFileAccess {
    private let base: any ConfigFileAccess
    private let state: ConfigFileAccessState

    /// `base` is the disk in the app and a fake in tests. `state` is the start's answer and does not change in a run.
    public init(base: any ConfigFileAccess, state: ConfigFileAccessState) {
        self.base = base
        self.state = state
    }

    /// Reads the file through `base`, or throws the blocked error when the file may not be used.
    public func read(_ url: URL) throws -> Data? {
        try requireOpen()
        return try base.read(url)
    }

    /// Writes the file through `base`, or throws the blocked error when the file may not be used.
    public func write(_ data: Data, to url: URL) throws {
        try requireOpen()
        try base.write(data, to: url)
    }

    /// Throws the blocked error with the stored message when the file may not be used.
    private func requireOpen() throws {
        if case .blocked(let message) = state {
            throw ConfigFileAccessBlocked(message: message)
        }
    }
}
