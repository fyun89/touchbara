/// How the bar looks: a solid colour or Liquid Glass, the classic colour and opacity, the glass tint and whether button
/// labels show. Both style branches are kept, so a save never drops the one that is not in use.
public struct Appearance: Equatable, Sendable {
    /// The two looks. The raw values are the words the config file uses.
    public enum Style: String, Sendable {
        case classic
        case glass
    }

    /// The classic opacity range, both ends included: `OpacityScale.range`, the one home of the slider rule
    /// the Appearance tab and the two mini screen sliders share. A value outside it makes the file unusable in
    /// this piece.
    public static let classicOpacityRange: ClosedRange<Double> = OpacityScale.range

    /// Today's look: a black classic bar at full opacity, no glass tint and labels on.
    public static let defaults = Appearance(
        style: .classic,
        classicColor: HexColor(red: 0, green: 0, blue: 0),
        classicOpacity: 1,
        glassTint: nil,
        labels: true)

    public let style: Style
    public let classicColor: HexColor
    public let classicOpacity: Double
    /// The tint of the glass, or nil for untinted glass.
    public let glassTint: HexColor?
    public let labels: Bool

    public init(
        style: Style, classicColor: HexColor, classicOpacity: Double, glassTint: HexColor?, labels: Bool
    ) {
        self.style = style
        self.classicColor = classicColor
        self.classicOpacity = classicOpacity
        self.glassTint = glassTint
        self.labels = labels
    }
}
