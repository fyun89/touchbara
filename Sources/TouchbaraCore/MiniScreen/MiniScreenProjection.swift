import CoreGraphics

/// Converts between the built-in display and the mini screen's map. The display is in top-left-origin global
/// coordinates, the same space as the window list. The map's origin is its own top-left corner, in map points.
/// One scale applies to both axes: screen points per map point, which is the display width over the map width.
public struct MiniScreenProjection: Equatable, Sendable {
    /// The display's frame in global coordinates.
    public let display: CGRect
    /// The map's width in map points.
    public let mapWidth: CGFloat

    /// The projection of `display` on a map `mapWidth` points wide. It is nil when a size is not a positive,
    /// finite number, so the scale is never a division by zero.
    public init?(display: CGRect, mapWidth: CGFloat) {
        guard Self.isPositive(display.width), Self.isPositive(display.height), Self.isPositive(mapWidth)
        else {
            return nil
        }
        self.display = display
        self.mapWidth = mapWidth
    }

    /// Screen points per map point: the display width over the map width.
    public var scale: CGFloat {
        display.width / mapWidth
    }

    /// The screen point that a map point stands for.
    public func screenPoint(fromMap point: CGPoint) -> CGPoint {
        CGPoint(x: display.minX + point.x * scale, y: display.minY + point.y * scale)
    }

    /// The map point that a screen point lies at.
    public func mapPoint(fromScreen point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - display.minX) / scale, y: (point.y - display.minY) / scale)
    }

    /// The map rectangle that a screen rectangle covers: its origin and its size, each divided by the scale.
    public func mapRect(fromScreen rect: CGRect) -> CGRect {
        CGRect(
            origin: mapPoint(fromScreen: rect.origin),
            size: CGSize(width: rect.width / scale, height: rect.height / scale))
    }

    /// True for a finite number above zero.
    private static func isPositive(_ value: CGFloat) -> Bool {
        value.isFinite && value > 0
    }
}
