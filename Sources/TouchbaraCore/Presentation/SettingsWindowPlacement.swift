import CoreGraphics

/// Where the Settings window starts on its first show: centred across the bar's display, with the middle of the upper
/// third of that display as its vertical centre. Pure: the caller reads the display and the frame size the window ends
/// up with, and puts the returned frame on the window. Rectangles are in top-left-origin global coordinates, the same
/// space as the bar's rows, so y grows downward.
public enum SettingsWindowPlacement {
    /// The room kept free above the window for the menu bar, in points.
    public static let topClearance: CGFloat = 40

    /// The frame of a window of `size` on `display`: centred across the display, in the upper third of it, never
    /// below the display and never closer to its top than `topClearance`. The size is the size that is kept, so the
    /// caller passes the frame size the window ends up with.
    public static func frame(size: CGSize, on display: CGRect) -> CGRect {
        let y = verticalOrigin(of: size.height, on: display)
        return CGRect(origin: CGPoint(x: display.midX - size.width / 2, y: y), size: size)
    }

    /// The vertical origin of a window of `height` on `display`: the middle of the upper third, which is the middle of
    /// the upper part of the display in top-left coordinates, moved up when the window would reach below its bottom
    /// edge, and never closer to its top edge than the clearance. The bottom limit is applied first and the clearance
    /// second, so the clearance wins when the window is taller than the room the display leaves.
    private static func verticalOrigin(of height: CGFloat, on display: CGRect) -> CGFloat {
        let centred = display.minY + display.height / 6 - height / 2
        let bottomLimit = display.maxY - height
        let topLimit = display.minY + topClearance
        return max(min(centred, bottomLimit), topLimit)
    }
}
