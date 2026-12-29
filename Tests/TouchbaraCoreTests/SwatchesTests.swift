import Testing

@testable import TouchbaraCore

@Suite("Colour swatches")
struct SwatchesTests {
    /// Input: the swatch row. Expected: eleven swatches, named White, Gray, Red, Orange, Yellow, Green, Mint, Teal,
    /// Blue, Purple and Pink, in that order. Why: the colour row shows them in this order.
    @Test("the eleven swatches come in the order the popover shows them")
    func swatchesAreElevenInOrder() {
        let names = Swatches.all.map(\.name)
        #expect(
            names == [
                "White", "Gray", "Red", "Orange", "Yellow", "Green", "Mint", "Teal", "Blue", "Purple", "Pink"
            ])
    }

    /// Input: the default swatch. Expected: White, which is `#FFFFFF`. Why: a symbol starts white until the user picks
    /// another colour.
    @Test("White is the default swatch")
    func whiteIsTheDefault() {
        #expect(Swatches.defaultSwatch.name == "White")
        #expect(Swatches.defaultSwatch.color.hex == "#FFFFFF")
    }

    /// Input: the button fill. Expected: `#383838`. Why: every swatch is checked against the opaque fill that bar
    /// buttons are drawn on, which is `BarTheme.buttonFill` in the app.
    @Test("the button fill is #383838, the colour bar buttons are drawn on")
    func buttonFillIsTheBarFill() {
        #expect(Swatches.buttonFill.hex == "#383838")
    }

    /// Input: each of the eleven swatches against the button fill. Expected: every one reaches 3 to 1. Why: a coloured
    /// symbol needs 3 to 1 non-text contrast to be seen (WCAG 2.2 SC 1.4.11).
    @Test("every swatch reaches 3 to 1 against the button fill")
    func everySwatchReachesThreeToOne() {
        for swatch in Swatches.all {
            let contrast = swatch.color.contrast(on: Swatches.buttonFill)
            #expect(contrast >= 3, "\(swatch.name) is \(contrast) to 1")
        }
    }

    /// Input: `#404040`, which is 1.13 to 1 against the button fill. Expected: the note "This colour is hard to see on
    /// the bar.". Why: a custom colour under 3 to 1 is still allowed, but the user is warned.
    @Test("a custom colour under 3 to 1 gets the hard to see note")
    func darkGreyGetsTheNote() {
        let grey = HexColor(red: 0x40, green: 0x40, blue: 0x40)
        #expect(Swatches.note(for: grey) == "This colour is hard to see on the bar.")
    }

    /// Input: `#FFFFFF`, which is 11.7 to 1 against the button fill. Expected: no note. Why: a colour that reaches
    /// 3 to 1 shows nothing extra.
    @Test("a custom colour that reaches 3 to 1 gets no note")
    func whiteGetsNoNote() {
        #expect(Swatches.note(for: HexColor(red: 0xFF, green: 0xFF, blue: 0xFF)) == nil)
    }

    /// Input: grey `#808080` (2.97 to 1) and grey `#818181` (3.01 to 1). Expected: the note for the first and
    /// none for the second. Why: 3 to 1 is the boundary, and no 8-bit grey sits exactly on it, so both sides
    /// are checked.
    @Test("the 3 to 1 boundary sits between grey 128 and grey 129")
    func boundaryIsBetweenTwoGreys() {
        #expect(Swatches.note(for: HexColor(red: 0x80, green: 0x80, blue: 0x80)) != nil)
        #expect(Swatches.note(for: HexColor(red: 0x81, green: 0x81, blue: 0x81)) == nil)
    }
}
