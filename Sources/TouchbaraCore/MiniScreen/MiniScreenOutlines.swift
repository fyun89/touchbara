import CoreGraphics

/// One window drawn on the mini screen: where it sits on the map, the names it carries, and the window it stands for.
public struct MiniScreenOutline: Equatable, Sendable {
    /// The side, in map points, from which the app's icon is drawn. The icon is a square of at least this size.
    public static let iconMinimumSide: CGFloat = 24
    /// The width and height, in map points, from which the app's name is drawn.
    public static let nameMinimumSize = CGSize(width: 60, height: 44)

    /// The window server's number for the window, or nil when the window list gave none.
    public let windowNumber: CGWindowID?
    /// The process that owns the window.
    public let ownerPID: pid_t
    /// The app's name, drawn under the icon.
    public let appName: String
    /// The name for the accessibility element: '<app name> window' for the front-most window of the app, and
    /// '<app name> window <n>' for the n-th window of the app, counted front to back.
    public let name: String
    /// The visible part of the window on the map, in map points.
    public let frame: CGRect

    /// An outline with the given window, owner, names and map frame.
    public init(
        windowNumber: CGWindowID?, ownerPID: pid_t, appName: String, name: String, frame: CGRect
    ) {
        self.windowNumber = windowNumber
        self.ownerPID = ownerPID
        self.appName = appName
        self.name = name
        self.frame = frame
    }

    /// True when the outline is at least as large as the icon's square.
    public var showsIcon: Bool {
        frame.width >= Self.iconMinimumSide && frame.height >= Self.iconMinimumSide
    }

    /// True when the outline is at least as large as the name's space.
    public var showsName: Bool {
        frame.width >= Self.nameMinimumSize.width && frame.height >= Self.nameMinimumSize.height
    }
}

/// Turns the window list into the mini screen's outlines. Pure: the caller passes the window list, the regular apps
/// and the projection, and gets back the outlines to draw.
public enum MiniScreenOutlines {
    /// The outlines to draw, back to front, so drawing them in order puts the front window last. A window is
    /// drawn when it is on layer 0, its process is a regular app other than Touchbara, and part of it lies on the
    /// built-in display. `windows` is given front to back, as the window list gives it, and that order names the
    /// windows of an app.
    public static func build(
        windows: [OnScreenWindow], regularApps: [pid_t: String], ownPID: pid_t,
        projection: MiniScreenProjection
    ) -> [MiniScreenOutline] {
        var countByApp: [pid_t: Int] = [:]
        var outlines: [MiniScreenOutline] = []
        for window in windows {
            guard
                let placed = placement(
                    of: window, regularApps: regularApps, ownPID: ownPID, projection: projection)
            else { continue }
            let ordinal = (countByApp[window.ownerPID] ?? 0) + 1
            countByApp[window.ownerPID] = ordinal
            outlines.append(
                MiniScreenOutline(
                    windowNumber: window.windowNumber, ownerPID: window.ownerPID, appName: placed.appName,
                    name: name(appName: placed.appName, ordinal: ordinal), frame: placed.frame))
        }
        return Array(outlines.reversed())
    }

    /// The app name and map frame of a window that is drawn, or nil when the window is left out.
    private static func placement(
        of window: OnScreenWindow, regularApps: [pid_t: String], ownPID: pid_t,
        projection: MiniScreenProjection
    ) -> (appName: String, frame: CGRect)? {
        guard window.layer == 0, window.ownerPID != ownPID, let appName = regularApps[window.ownerPID] else {
            return nil
        }
        let visible = window.bounds.intersection(projection.display)
        guard !visible.isNull, !visible.isEmpty else { return nil }
        return (appName, projection.mapRect(fromScreen: visible))
    }

    /// The accessibility name of the `ordinal`-th window of an app, counted from 1 in front-to-back order.
    static func name(appName: String, ordinal: Int) -> String {
        ordinal == 1 ? "\(appName) window" : "\(appName) window \(ordinal)"
    }
}
