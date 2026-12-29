import Testing

@testable import TouchbaraCore

@Suite("Contrast between two colours")
struct HexColorContrastTests {
    /// Input: white and black. Expected: 21 to 1, the highest ratio WCAG allows. Why: black on white is the reference
    /// point that every other ratio is measured against (WCAG 2.2 relative luminance).
    @Test("black on white is 21 to 1")
    func blackAndWhiteAreTwentyOneToOne() {
        let white = HexColor(red: 255, green: 255, blue: 255)
        let black = HexColor(red: 0, green: 0, blue: 0)
        #expect(abs(white.contrast(on: black) - 21) < 0.0001)
    }

    /// Input: the button fill `#383838` against itself. Expected: 1 to 1. Why: no difference in lightness gives the
    /// lowest ratio.
    @Test("a colour against itself is 1 to 1")
    func sameColourIsOneToOne() {
        let fill = Swatches.buttonFill
        #expect(abs(fill.contrast(on: fill) - 1) < 0.0001)
    }

    /// Input: `#404040` and the button fill, each measured against the other. Expected: the same ratio, about 1.13 to
    /// 1. Why: the order of the two colours does not change the ratio, and `#404040` is the edge case of the custom
    /// colour note.
    @Test("the order of the two colours does not change the ratio")
    func orderDoesNotMatter() {
        let grey = HexColor(red: 0x40, green: 0x40, blue: 0x40)
        let fill = Swatches.buttonFill
        #expect(abs(grey.contrast(on: fill) - 1.1309) < 0.0001)
        #expect(abs(fill.contrast(on: grey) - grey.contrast(on: fill)) < 0.0000001)
    }

    /// Input: white against the button fill. Expected: about 11.7 to 1. Why: the fill is dark, so white symbols read
    /// clearly on it, and white is the default swatch.
    @Test("white on the button fill is about 11.7 to 1")
    func whiteOnTheFill() {
        let white = HexColor(red: 255, green: 255, blue: 255)
        #expect(abs(white.contrast(on: Swatches.buttonFill) - 11.7258) < 0.0001)
    }
}
