import Testing

@testable import TouchbaraCore

/// The rules of the Appearance tab: the opacity slider steps in five percent jumps and never leaves its
/// range, the percent text under the slider, when a button keeps its title with the labels off, and when the
/// note about light bar colours shows.
@Suite("Appearance rules")
struct AppearanceRulesTests {
    /// A bar of `style` whose classic colour is `colour`, at 85 percent, untinted, with labels on.
    private static func bar(style: Appearance.Style, colour: HexColor) -> Appearance {
        Appearance(style: style, classicColor: colour, classicOpacity: 0.85, glassTint: nil, labels: true)
    }

    /// White, the lightest colour there is.
    private static let white = HexColor(red: 255, green: 255, blue: 255)
    /// Mid grey 128, near the light threshold, so the answer comes from `HexColor.isLight` itself.
    private static let midGrey = HexColor(red: 128, green: 128, blue: 128)
    /// Black, the default classic colour.
    private static let black = HexColor(red: 0, green: 0, blue: 0)
    /// `#E0E0E0`, a light grey that a person would call light.
    private static let lightGrey = HexColor(red: 224, green: 224, blue: 224)

    /// Input: 0.83, which sits between the 0.80 and 0.85 steps and is nearer to 0.85, and 0.325, which sits
    /// between 0.30 and 0.35. Expected: 0.85 and 0.35. Why: the opacity slider only offers five percent
    /// steps, so a value that is not on a step moves to the nearer step, and a half step rounds away from
    /// zero.
    @Test("a value between two steps goes to the nearer step")
    func valueBetweenStepsMovesToTheNearerStep() {
        #expect(AppearanceRules.steppedOpacity(0.83) == 0.85)
        #expect(AppearanceRules.steppedOpacity(0.325) == 0.35)
        #expect(AppearanceRules.steppedOpacity(0.31) == 0.3)
    }

    /// Input: 0.2, 0 and -0.4, all below the range. Expected: 0.3 for each, the lower end of the range. Why: a
    /// value outside `Appearance.classicOpacityRange` would make the config file unusable in this piece,
    /// so it is clamped into the range instead of being stored.
    @Test("a value below the range steps up to the lower end")
    func valueBelowTheRangeIsClampedUp() {
        #expect(AppearanceRules.steppedOpacity(0.2) == 0.3)
        #expect(AppearanceRules.steppedOpacity(0) == 0.3)
        #expect(AppearanceRules.steppedOpacity(-0.4) == 0.3)
    }

    /// Input: 1.7 and 5, both above the range. Expected: 1 for each, full opacity. Why: the range ends at 1, so
    /// a value above it is clamped to the upper end.
    @Test("a value above the range is clamped to full opacity")
    func valueAboveTheRangeIsClampedDown() {
        #expect(AppearanceRules.steppedOpacity(1.7) == 1)
        #expect(AppearanceRules.steppedOpacity(5) == 1)
    }

    /// Input: 0.8, 0.3, 0.35, 0.55 and 1, each exactly on a step. Expected: the very same value, equal to the
    /// literal with no rounding drift. Why: a value already on a step must come back unchanged, or a saved look
    /// would creep away from the value in the file each time it is stepped.
    @Test("a value already on a step comes back exactly as it went in")
    func valueOnAStepIsUnchanged() {
        for value in [0.8, 0.3, 0.35, 0.55, 1.0] {
            #expect(AppearanceRules.steppedOpacity(value) == value, "\(value)")
        }
    }

    /// Input: NaN, a value that is not a number at all. Expected: 1, the default opacity. Why: a broken reading
    /// must never reach the config file, and the default opacity is full opacity.
    @Test("a missing value gives the default opacity")
    func missingValueGivesTheDefaultOpacity() {
        #expect(AppearanceRules.steppedOpacity(Double.nan) == 1)
        #expect(AppearanceRules.steppedOpacity(Double.nan) == Appearance.defaults.classicOpacity)
    }

    /// Input: every step from 0.3 to 1.0 in five percent jumps, the whole offered slider range. Expected: each
    /// one stays inside `Appearance.classicOpacityRange`, comes back unchanged and is a multiple of five
    /// percent. Why: the slider offers only these values, so none of them may be stepped away or leave the
    /// range the config reader accepts.
    @Test("every step of the slider stays inside the range and on a five percent step")
    func everySliderStepStaysInPlace() {
        for value in stride(from: 0.3, through: 1.0, by: 0.05) {
            let stepped = AppearanceRules.steppedOpacity(value)
            #expect(Appearance.classicOpacityRange.contains(stepped), "\(value)")
            #expect(abs(stepped - value) < 0.000_001, "\(value)")
            #expect(abs(stepped * 20 - (stepped * 20).rounded()) < 0.000_001, "\(value)")
        }
    }

    /// Input: 0.85, 1 and 0.3. Expected: 85, 100 and 30. Why: the label under the slider shows the opacity as a
    /// whole percent of the bar.
    @Test("an opacity reads as a whole percent")
    func opacityReadsAsAPercent() {
        #expect(AppearanceRules.opacityPercent(0.85) == 85)
        #expect(AppearanceRules.opacityPercent(1) == 100)
        #expect(AppearanceRules.opacityPercent(0.3) == 30)
    }

    /// Input: 0.85, 1 and 0.3. Expected: "85 %", "100 %" and "30 %", each with one normal space before the
    /// percent sign and no non-breaking space. Why: this is the text the slider shows, so it is written the
    /// same way as the percents elsewhere in the app.
    @Test("the percent text is the number, a normal space and the percent sign")
    func percentText() {
        #expect(AppearanceRules.opacityText(0.85) == "85 %")
        #expect(AppearanceRules.opacityText(1) == "100 %")
        #expect(AppearanceRules.opacityText(0.3) == "30 %")
        #expect(AppearanceRules.opacityText(0.85).contains(" "))
        #expect(AppearanceRules.opacityText(0.85).contains("\u{A0}") == false)
    }

    /// Input: the four combinations of a known symbol and the labels on or off. Expected: true whenever the
    /// labels are on, and with the labels off true only for an item that has no symbol the system knows. Why:
    /// F3 and F11 have known symbols, so hiding the labels hides the title text of an item that has one, while
    /// an item without a known symbol keeps its title as its only label.
    @Test("a title shows unless the labels are off and the symbol is known")
    func titleShowsUnlessLabelsAreOffAndTheSymbolIsKnown() {
        #expect(AppearanceRules.showsTitle(symbolKnown: true, labelsOn: true))
        #expect(AppearanceRules.showsTitle(symbolKnown: false, labelsOn: true))
        #expect(AppearanceRules.showsTitle(symbolKnown: false, labelsOn: false))
        #expect(AppearanceRules.showsTitle(symbolKnown: true, labelsOn: false) == false)
    }

    /// Input: a classic bar with `#E0E0E0` as its colour. Expected: the light colour note shows. Why: the app
    /// warns when the Classic bar colour is light, because white text on it is hard to read.
    @Test("a classic bar with a light colour shows the note")
    func classicLightBarShowsTheNote() {
        let classic = Self.bar(style: .classic, colour: Self.lightGrey)
        #expect(AppearanceRules.showsLightColourNote(classic))
        #expect(Self.lightGrey.isLight)
    }

    /// Input: a classic black bar, the default colour. Expected: no note. Why: black is not light, so white text
    /// on it is easy to read.
    @Test("a classic black bar shows no note")
    func classicBlackBarShowsNoNote() {
        let classic = Self.bar(style: .classic, colour: Self.black)
        #expect(AppearanceRules.showsLightColourNote(classic) == false)
    }

    /// Input: a glass bar whose classic colour is `#E0E0E0`. Expected: no note. Why: the note is about the
    /// Classic bar colour, and a glass bar does not show that colour.
    @Test("a glass bar shows no note whatever its classic colour is")
    func glassBarShowsNoNote() {
        let glass = Self.bar(style: .glass, colour: Self.lightGrey)
        #expect(AppearanceRules.showsLightColourNote(glass) == false)
    }

    /// Input: white, mid grey 128 and black, at the edges of the light threshold. Expected: the note shows for
    /// white, does not show for black, and for mid grey it follows `HexColor.isLight` exactly. Why: the rule
    /// must give the same answer about lightness as the rest of the app instead of a guessed value at the
    /// threshold.
    @Test("the note follows the light threshold of the colour at both edges")
    func noteFollowsTheLightThreshold() {
        let whiteBar = Self.bar(style: .classic, colour: Self.white)
        let greyBar = Self.bar(style: .classic, colour: Self.midGrey)
        let blackBar = Self.bar(style: .classic, colour: Self.black)
        #expect(AppearanceRules.showsLightColourNote(whiteBar))
        #expect(Self.white.isLight)
        #expect(AppearanceRules.showsLightColourNote(greyBar) == Self.midGrey.isLight)
        #expect(AppearanceRules.showsLightColourNote(blackBar) == false)
        #expect(Self.black.isLight == false)
    }

    /// Input: the note text of the API. Expected: "Light colours make text on the bar hard to read.", with no
    /// em-dash. Why: the same sentence sits under the Classic colour control, so the test holds it to those
    /// words.
    @Test("the light colour note is the exact sentence of the API")
    func lightColourNoteText() {
        #expect(AppearanceRules.lightColourNote == "Light colours make text on the bar hard to read.")
        #expect(AppearanceRules.lightColourNote.contains("\u{2014}") == false)
    }
}
