import Testing

@testable import TouchbaraCore

/// The ground colour of the bar: the one colour that the bar paints its ground in and that the edit grid's slats
/// take their ink from. A classic bar's ground is its classic colour, a glass bar's ground is its tint, and an
/// untinted glass bar's ground is the glass base, which is dark. The opacity is not part of the colour, so it never
/// changes the ink.
@Suite("The ground colour of the bar")
struct GroundColourTests {
    /// A bar of `style` with the given classic colour and tint, at 40 percent opacity, so that the opacity can never be
    /// the reason for a colour.
    private static func bar(style: Appearance.Style, classic: HexColor, tint: HexColor?) -> Appearance {
        Appearance(style: style, classicColor: classic, classicOpacity: 0.4, glassTint: tint, labels: true)
    }

    /// White, the lightest colour there is.
    private static let white = HexColor(red: 255, green: 255, blue: 255)
    /// A bright blue, a dark colour that a tint can be.
    private static let blue = HexColor(red: 30, green: 144, blue: 255)
    /// Yellow, a light colour that a tint can be.
    private static let yellow = HexColor(red: 255, green: 255, blue: 0)

    /// Input: a classic bar at white with 40 percent opacity. Expected: white. Why: the classic ground is the classic
    /// colour. The opacity is the alpha the paint takes on its own, so it is not part of the colour.
    @Test("a classic bar's ground is its classic colour, whatever the opacity")
    func classicGroundIsTheClassicColour() {
        let appearance = Self.bar(style: .classic, classic: Self.white, tint: nil)
        #expect(GroundColour.colour(for: appearance) == Self.white)
    }

    /// Input: a glass bar tinted blue, whose classic colour is white. Expected: blue. Why: a tinted glass takes its
    /// tint as the ground. The classic colour is kept for a switch back to the classic bar, and it does not decide the
    /// ground of the glass.
    @Test("a glass bar's ground is its tint, and not its classic colour")
    func glassGroundIsTheTint() {
        let appearance = Self.bar(style: .glass, classic: Self.white, tint: Self.blue)
        #expect(GroundColour.colour(for: appearance) == Self.blue)
    }

    /// Input: a glass bar with no tint. Expected: `GroundColour.glassBase`. Why: the flat fallback paints on that base,
    /// so the ground the slats read is the colour the bar is painted on.
    @Test("an untinted glass bar's ground is the glass base")
    func untintedGlassGroundIsTheGlassBase() {
        let appearance = Self.bar(style: .glass, classic: Self.white, tint: nil)
        #expect(GroundColour.colour(for: appearance) == GroundColour.glassBase)
    }

    /// Input: the glass base. Expected: white ink. Why: the glass base is a dark ground, and white is the ink that
    /// stays readable on a dark ground, so an untinted glass bar keeps the white slats of the default bar.
    @Test("the glass base is a dark ground, so its slats are white")
    func glassBaseGivesWhiteSlats() {
        #expect(GridSlats.ink(onGround: GroundColour.glassBase) == .white)
    }

    /// Input: a classic bar at white. Expected: black ink. Why: a light Classic colour flips the slats to
    /// black. Before this, the slats read the default black and never the colour the user chose.
    @Test("a light Classic colour gives black slats")
    func lightClassicColourGivesBlackSlats() {
        let appearance = Self.bar(style: .classic, classic: Self.white, tint: nil)
        #expect(GridSlats.ink(onGround: GroundColour.colour(for: appearance)) == .black)
    }

    /// Input: a classic bar at blue, which is dark. Expected: white ink. Why: the dark Classic colour keeps the white
    /// slats the default black bar has, so a dark colour the user picks does not change the look of the grid.
    @Test("a dark Classic colour gives white slats")
    func darkClassicColourGivesWhiteSlats() {
        let appearance = Self.bar(style: .classic, classic: Self.blue, tint: nil)
        #expect(GridSlats.ink(onGround: GroundColour.colour(for: appearance)) == .white)
    }

    /// Input: a classic bar at white with 30 percent opacity. Expected: black ink. Why: the slats keep their own alpha
    /// and do not multiply with the bar's opacity, so the ink follows the colour alone. A low opacity leaves
    /// the desktop as the ground, which is noted and not solved here.
    @Test("the opacity of a classic bar does not change its slat ink")
    func opacityDoesNotChangeTheInk() {
        let appearance = Appearance(
            style: .classic, classicColor: Self.white, classicOpacity: 0.3, glassTint: nil, labels: true)
        #expect(GridSlats.ink(onGround: GroundColour.colour(for: appearance)) == .black)
    }

    /// Input: a glass bar tinted yellow, which is light, and a glass bar tinted blue, which is dark. Expected: black
    /// ink for the yellow tint and white ink for the blue one. Why: a light tint uses the light-ground rule,
    /// the same rule as a light Classic colour.
    @Test("a light glass tint gives black slats, and a dark one white")
    func glassTintFollowsTheLightGroundRule() {
        let light = Self.bar(style: .glass, classic: Self.white, tint: Self.yellow)
        let dark = Self.bar(style: .glass, classic: Self.white, tint: Self.blue)
        #expect(GridSlats.ink(onGround: GroundColour.colour(for: light)) == .black)
        #expect(GridSlats.ink(onGround: GroundColour.colour(for: dark)) == .white)
    }

    /// Input: a glass bar tinted blue whose classic colour is white. Expected: white ink. Why: the slats of a glass bar
    /// follow its tint, so a light classic colour that the glass does not show cannot turn them black.
    @Test("a glass bar's slats follow its tint, not the classic colour it keeps")
    func glassSlatsIgnoreTheClassicColour() {
        let appearance = Self.bar(style: .glass, classic: Self.white, tint: Self.blue)
        #expect(GridSlats.ink(onGround: GroundColour.colour(for: appearance)) == .white)
    }
}
