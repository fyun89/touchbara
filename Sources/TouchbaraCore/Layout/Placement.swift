import CoreGraphics

/// Where one item goes: its index in the group and its horizontal span. Y and height come from the bar.
public struct Placement: Equatable, Sendable {
    public let index: Int
    public let x: CGFloat
    public let width: CGFloat

    public init(index: Int, x: CGFloat, width: CGFloat) {
        self.index = index
        self.x = x
        self.width = width
    }
}
