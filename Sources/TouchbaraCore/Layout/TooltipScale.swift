import CoreGraphics

/// The sizes of a tooltip drawn at the scale of the bar it belongs to: its font size, the size of its label and the
/// scale an anchor is drawn at. At full size every value is the theme's own. Pure arithmetic, so the rule holds
/// without a window or a font.
public enum TooltipScale {
    /// The font size of a tooltip whose base font is `base` points, drawn at `factor`.
    public static func fontSize(base: CGFloat, factor: CGFloat) -> CGFloat {
        base * factor
    }

    /// The size of a tooltip label whose text measures `textSize`, with `basePadding` points of padding on every
    /// side, drawn at `factor`. The padding scales with the factor, and the text is measured at the scaled font.
    public static func size(textSize: CGSize, basePadding: CGFloat, factor: CGFloat) -> CGSize {
        let padding = basePadding * factor
        return CGSize(width: textSize.width + 2 * padding, height: textSize.height + 2 * padding)
    }

    /// The scale an anchor is drawn at: the width it takes on the screen over its design width. An anchor with no
    /// design width that is positive gives 1, since a width that is not positive gives no ratio.
    public static func drawnFactor(drawnWidth: CGFloat, designWidth: CGFloat) -> CGFloat {
        guard designWidth > 0 else { return 1 }
        return drawnWidth / designWidth
    }
}
