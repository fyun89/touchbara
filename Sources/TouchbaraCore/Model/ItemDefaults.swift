import CoreGraphics

/// Widths used when a config item gives none, and the plain spacer width. The fixed spacer widths are in
/// SpacerVariant, which takes them from WidthUnits, so they follow the grid unit.
/// Public for `groupSwitchWidth`, which the default argument of `LayoutEngine.layout` names, and for `pinWidth`,
/// the pin button that `LayoutEngine` places left of the group switch. The other members are internal.
public enum ItemDefaults {
    /// The default button is 3 grid units, 60 points.
    static let buttonWidth: CGFloat = WidthUnits.width(units: 3)
    /// The plain spacer. WidthUnits builds the grid unit from this value, so it stays a literal.
    static let spacerWidth: CGFloat = 16
    static let sliderMinimum: CGFloat = 120
    static let sliderPreferred: CGFloat = 240
    /// The implicit group switch at the right end of a bar with two or more groups: 7 grid units, 148 points.
    public static let groupSwitchWidth: CGFloat = WidthUnits.width(units: 7)
    /// The pin button of a bar with two or more groups, directly left of the group switch with one gap between them:
    /// 2 grid units, 38 points.
    public static let pinWidth: CGFloat = WidthUnits.width(units: 2)
}
