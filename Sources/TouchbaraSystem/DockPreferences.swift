import Foundation
import TouchbaraCore

/// The two Dock settings Touchbara needs, read from the `com.apple.dock` preferences domain.
public struct DockPreferences: Equatable, Sendable {
    public var edge: DockEdge
    public var autohide: Bool

    public init(edge: DockEdge, autohide: Bool) {
        self.edge = edge
        self.autohide = autohide
    }

    /// Reads `orientation` (bottom, left, right or top) and `autohide`. An unset orientation is the bottom edge,
    /// and an unset autohide is off, which are the macOS defaults.
    public static func current() -> DockPreferences {
        let domain = "com.apple.dock" as CFString
        let orientation = CFPreferencesCopyAppValue("orientation" as CFString, domain) as? String
        let autohide = CFPreferencesCopyAppValue("autohide" as CFString, domain) as? Bool
        return DockPreferences(edge: edge(named: orientation), autohide: autohide ?? false)
    }

    /// The edge for an orientation name. An unknown or missing name counts as the bottom edge.
    static func edge(named name: String?) -> DockEdge {
        switch name {
        case "left":
            return .left
        case "right":
            return .right
        case "top":
            return .top
        default:
            return .bottom
        }
    }
}
