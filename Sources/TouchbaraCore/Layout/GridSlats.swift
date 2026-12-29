import CoreGraphics

/// The edit grid's slats: one faint vertical line at the start of every grid unit of a bar, and the ink a slat takes
/// on the bar's ground. Pure: no AppKit.
///
/// A slat is a guide for the eye and not a snap grid, since items snap into order instead, so this holds only
/// where each slat sits and which ink it takes. The bar's own view draws them.
public enum GridSlats {
    /// The ink a slat takes on a ground: white on a dark ground, black on a light one.
    public enum Ink: Equatable, Sendable {
        /// White ink, for a ground that white text stays readable on.
        case white
        /// Black ink, for a light ground, where white ink would disappear.
        case black
    }

    /// The x of each slat of a bar `barWidth` points wide, in ascending order, from the leading inset: `edgeInset`
    /// itself, then `unit` further for each next unit, and nothing past `barWidth - edgeInset`. Every x is
    /// `edgeInset + CGFloat(k) * unit` for a whole `k`, so no error builds up along the row.
    ///
    /// No slats when the bar is not finite, when `unit` is not above 0, or when the bar leaves no room between the
    /// two insets, so a caller need not guard the drawing itself. Nothing here can trap.
    public static func positions(
        barWidth: CGFloat, edgeInset: CGFloat = BarMargins.edgeInset, unit: CGFloat = WidthUnits.gridUnit
    ) -> [CGFloat] {
        guard barWidth.isFinite, unit.isFinite, unit > 0 else { return [] }
        let room = barWidth - 2 * edgeInset
        guard room >= 0 else { return [] }
        let units = (room / unit).rounded(.down)
        // The count is capped before the conversion to Int, since an enormous finite width would trap there.
        guard units < CGFloat(Int.max) else { return [] }
        let count = Int(units) + 1
        return (0..<count).map { edgeInset + CGFloat($0) * unit }
    }

    /// The ink slats take on `ground`: `.black` exactly when the ground is light,
    /// which `HexColor.isLight` owns, and `.white` otherwise. Lightness has one home, so the slats hold
    /// no second opinion of their own.
    public static func ink(onGround ground: HexColor) -> Ink {
        ground.isLight ? .black : .white
    }
}
