import CoreGraphics

/// The Touch Bar's place on the built-in display, in top-left global points: the display's frame and the bar's row.
public struct MiniScreenBar: Equatable, Sendable {
    public let display: CGRect
    public let row: CGRect

    public init(display: CGRect, row: CGRect) {
        self.display = display
        self.row = row
    }
}
