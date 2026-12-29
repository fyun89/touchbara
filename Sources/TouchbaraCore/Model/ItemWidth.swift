import CoreGraphics

/// How wide a bar item is. A fixed item keeps its width. A flexible item asks for its preferred width
/// and shrinks toward its minimum when the bar is full.
public enum ItemWidth: Equatable, Sendable {
    case fixed(CGFloat)
    case flexible(minimum: CGFloat, preferred: CGFloat)

    /// The width the item asks for when there is room.
    public var preferred: CGFloat {
        switch self {
        case .fixed(let width):
            return width
        case .flexible(_, let preferred):
            return preferred
        }
    }

    /// The narrowest the item may become when the bar is full.
    public var minimum: CGFloat {
        switch self {
        case .fixed(let width):
            return width
        case .flexible(let minimum, _):
            return minimum
        }
    }
}
