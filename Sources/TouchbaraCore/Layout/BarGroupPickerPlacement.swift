import CoreGraphics

/// Where the group picker goes: above the switch button when the display has room there, otherwise below it, with its
/// right edge on the button's right edge and inside the display's width. Pure arithmetic on top-left global rectangles.
public enum BarGroupPickerPlacement {
    /// The rectangle for a picker of `size` beside `anchor`, the switch button's rectangle, kept inside `display`, the
    /// bar display's frame. `gap` is the space between the button and the picker. A picker wider than the display is
    /// narrowed to the display's width.
    public static func frame(size: CGSize, anchor: CGRect, display: CGRect, gap: CGFloat) -> CGRect {
        let width = min(size.width, display.width)
        let left = min(max(anchor.maxX - width, display.minX), display.maxX - width)
        let aboveY = anchor.minY - gap - size.height
        let fitsAbove = aboveY >= display.minY && aboveY + size.height <= display.maxY
        let top = fitsAbove ? aboveY : anchor.maxY + gap
        return CGRect(x: left, y: top, width: width, height: size.height)
    }
}
