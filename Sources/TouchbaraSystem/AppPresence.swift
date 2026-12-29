import AppKit

/// Whether one app is on this Mac and whether it is running now.
public struct AppPresenceStatus: Equatable, Sendable {
    /// True when an app with the bundle id is installed on this Mac.
    public let installed: Bool
    /// True when an app with the bundle id is running now.
    public let running: Bool
}

/// The two questions Touchbara asks macOS about an app, by its bundle id. The live answers come from the
/// workspace; the tests answer with a fake.
public protocol AppPresenceSource: Sendable {
    /// True when an app with `bundleID` is installed on this Mac.
    func isInstalled(bundleID: String) -> Bool
    /// True when an app with `bundleID` is running now.
    func isRunning(bundleID: String) -> Bool
}

/// The installed and running state of an app, read through a source.
public struct AppPresence: Sendable {
    private let source: any AppPresenceSource

    /// Reads the state of apps through `source`.
    public init(source: any AppPresenceSource) {
        self.source = source
    }

    /// The installed and running state of the app with `bundleID`.
    public func status(bundleID: String) -> AppPresenceStatus {
        AppPresenceStatus(
            installed: source.isInstalled(bundleID: bundleID),
            running: source.isRunning(bundleID: bundleID))
    }
}

/// The live answers: the workspace finds an app's bundle by its id, and the running applications with that id.
public struct WorkspaceAppPresenceSource: AppPresenceSource {
    /// Creates the live source. It holds no state, so one value serves every question.
    public init() {}

    /// True when the workspace finds an application bundle with `bundleID`.
    public func isInstalled(bundleID: String) -> Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
    }

    /// True when at least one running application has `bundleID`.
    public func isRunning(bundleID: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }
}
