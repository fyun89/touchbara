import CoreGraphics

/// What the planner needs to know about the Dock and the screen. The system layer reads it on every tick.
public struct DockEnvironment: Equatable, Sendable {
    public var edge: DockEdge
    public var autohide: Bool
    /// Whether the Dock is on the bar's display, the built-in display. The bar is drawn there only, and a reservation is made
    /// only then. The name is kept from the main screen rule, and it now means the bar's display.
    public var isOnMainScreen: Bool
    /// The bar's display frame in top-left-origin global coordinates, or zero when there is no bar display.
    public var screenFrame: CGRect

    public init(edge: DockEdge, autohide: Bool, isOnMainScreen: Bool, screenFrame: CGRect) {
        self.edge = edge
        self.autohide = autohide
        self.isOnMainScreen = isOnMainScreen
        self.screenFrame = screenFrame
    }
}
