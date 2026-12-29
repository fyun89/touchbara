import CoreGraphics

/// The margins of the bar, in points. The layout defaults both to 0, and the bar and its views pass these values in,
/// so a margin is changed here and nowhere else.
public enum BarMargins {
    /// The space between an item and the next one, the mode switch included.
    public static let gap: CGFloat = 6
    /// The space between the row and the left and right screen edges, where the rounded display corners sit.
    public static let edgeInset: CGFloat = 14
}
