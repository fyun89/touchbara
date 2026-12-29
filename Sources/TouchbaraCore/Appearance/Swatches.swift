/// A named colour of the icon popover's colour row.
public struct Swatch: Equatable, Sendable {
    public let name: String
    public let color: HexColor

    public init(name: String, color: HexColor) {
        self.name = name
        self.color = color
    }
}

/// The colour row of the icon popover, and the note for a custom colour that is hard to see on the bar.
public enum Swatches {
    /// The opaque fill every bar button is drawn on: `BarTheme.buttonFill` in the app, which is white at 22 percent.
    public static let buttonFill = HexColor(red: 0x38, green: 0x38, blue: 0x38)

    /// The least contrast a swatch, or a custom colour without a note, has against `buttonFill` (WCAG 2.2 SC 1.4.11).
    public static let minimumContrast = 3.0

    /// The note a custom colour shows when it is under `minimumContrast`.
    public static let hardToSeeText = "This colour is hard to see on the bar."

    /// The swatches in the order the colour row shows them.
    public static let all: [Swatch] = [
        white, gray, red, orange, yellow, green, mint, teal, blue, purple, pink
    ]

    /// The swatch a symbol starts with: White, until the user picks another colour.
    public static let defaultSwatch: Swatch = white

    /// The note for a custom colour: nil when it reaches `minimumContrast` against `buttonFill`, else `hardToSeeText`.
    public static func note(for color: HexColor) -> String? {
        color.contrast(on: buttonFill) < minimumContrast ? hardToSeeText : nil
    }

    private static let white = Swatch(name: "White", color: HexColor(red: 0xFF, green: 0xFF, blue: 0xFF))
    private static let gray = Swatch(name: "Gray", color: HexColor(red: 0x8E, green: 0x8E, blue: 0x93))
    private static let red = Swatch(name: "Red", color: HexColor(red: 0xFF, green: 0x45, blue: 0x3A))
    private static let orange = Swatch(name: "Orange", color: HexColor(red: 0xFF, green: 0x9F, blue: 0x0A))
    private static let yellow = Swatch(name: "Yellow", color: HexColor(red: 0xFF, green: 0xD6, blue: 0x0A))
    private static let green = Swatch(name: "Green", color: HexColor(red: 0x32, green: 0xD7, blue: 0x4B))
    private static let mint = Swatch(name: "Mint", color: HexColor(red: 0x63, green: 0xE6, blue: 0xE2))
    private static let teal = Swatch(name: "Teal", color: HexColor(red: 0x40, green: 0xC8, blue: 0xE0))
    private static let blue = Swatch(name: "Blue", color: HexColor(red: 0x0A, green: 0x84, blue: 0xFF))
    private static let purple = Swatch(name: "Purple", color: HexColor(red: 0xBF, green: 0x5A, blue: 0xF2))
    private static let pink = Swatch(name: "Pink", color: HexColor(red: 0xFF, green: 0x37, blue: 0x5F))
}
