import CoreGraphics

/// The Dock's reserved rect in top-left-origin global coordinates, with the system's `reason` value.
/// The reason is read with the rect and passed back unchanged when the rect is set.
public struct DockRect: Equatable, Codable, Sendable {
    public var rect: CGRect
    public var reason: Int

    public init(rect: CGRect, reason: Int) {
        self.rect = rect
        self.reason = reason
    }
}
