/// The colour the bar's ground takes for one look. The bar paints its ground in it, and the edit grid's slats take
/// their ink from it, so one colour decides both: a light Classic colour and a light glass tint each give black
/// slats. Pure, so the app asks Core for the colour and works it out nowhere else.
public enum GroundColour {
    /// The base of a glass with no tint. The flat fallback paints on it, and the slats read it as a dark ground.
    public static let glassBase = HexColor(red: 26, green: 26, blue: 26)

    /// The colour of the ground for `appearance`: the classic colour of a classic bar, and the tint of a glass bar,
    /// or `glassBase` when the glass has no tint. The opacity is not part of the colour: the paint takes its alpha
    /// alone, and the slats keep their own.
    public static func colour(for appearance: Appearance) -> HexColor {
        switch appearance.style {
        case .classic:
            return appearance.classicColor
        case .glass:
            return appearance.glassTint ?? glassBase
        }
    }
}
