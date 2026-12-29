import Testing

@testable import TouchbaraCore

@Suite("Hex colours")
struct HexColorTests {
    /// Input: `#1E90FF`. Expected: red 30, green 144 and blue 255, one byte per channel. Why: a colour in the config
    /// is written `#RRGGBB` in sRGB.
    @Test("a six digit hex colour parses into its red, green and blue bytes")
    func parsesSixDigitForm() {
        let color = HexColor(hex: "#1E90FF")
        #expect(color?.red == 30)
        #expect(color?.green == 144)
        #expect(color?.blue == 255)
        #expect(color == HexColor(red: 30, green: 144, blue: 255))
    }

    /// Input: `#1e90ff` in lowercase, and white and black built from their bytes. Expected: `#1E90FF`, `#FFFFFF` and
    /// `#000000`, each in full with six digits. Why: either case is read, and the one printed form is uppercase.
    @Test("lowercase digits are read and the colour prints in uppercase")
    func printsUppercase() {
        #expect(HexColor(hex: "#1e90ff")?.hex == "#1E90FF")
        #expect(HexColor(red: 255, green: 255, blue: 255).hex == "#FFFFFF")
        #expect(HexColor(red: 0, green: 0, blue: 0).hex == "#000000")
    }

    /// Input: `1E90FF` (no #), `#FFF` (shorthand), `#1E90FFAA` (with alpha), the empty text, `#`, `#1E90F` and
    /// `#1E90FFF`. Expected: no colour for any of them. Why: only the six digit `#RRGGBB` form is a colour.
    @Test("text that is not exactly #RRGGBB is not a colour")
    func rejectsOtherForms() {
        for text in ["1E90FF", "#FFF", "#1E90FFAA", "", "#", "#1E90F", "#1E90FFF"] {
            #expect(HexColor(hex: text) == nil, "\(text)")
        }
    }

    /// Input: `#GG0000` and `#12345G`. Expected: no colour for either. Why: every digit after the # must be
    /// hexadecimal, so a typo is refused rather than read as another colour.
    @Test("a character that is not a hexadecimal digit is not a colour")
    func rejectsNonHexDigits() {
        #expect(HexColor(hex: "#GG0000") == nil)
        #expect(HexColor(hex: "#12345G") == nil)
    }

    /// Input: `#000000` and `#FFFFFF`. Expected: black is not light and white is light. Why: "light" means white
    /// text on the colour would have less than 3:1 contrast. Black gives 21:1 and white gives 1:1 (WCAG relative
    /// luminance, sRGB).
    @Test("black is not light and white is light")
    func blackIsNotLightAndWhiteIs() {
        #expect(HexColor(hex: "#000000")?.isLight == false)
        #expect(HexColor(hex: "#FFFFFF")?.isLight == true)
    }

    /// Input: red `#FF0000` (4.00:1 against white), blue `#0000FF` (8.59:1), green `#00FF00` (1.37:1) and yellow
    /// `#FFFF00` (1.07:1). Expected: red and blue are not light, green and yellow are light. Why: lightness comes
    /// from the luminance of the whole colour, not from one channel.
    @Test("saturated colours are light or not by their contrast against white")
    func saturatedColoursFollowLuminance() {
        #expect(HexColor(hex: "#FF0000")?.isLight == false)
        #expect(HexColor(hex: "#0000FF")?.isLight == false)
        #expect(HexColor(hex: "#00FF00")?.isLight == true)
        #expect(HexColor(hex: "#FFFF00")?.isLight == true)
    }

    /// Input: `#949494` (3.03:1 against white) and `#959595` (2.99:1). Expected: `#949494` is not light and
    /// `#959595` is light. Why: the 3:1 boundary sits between these two greys, because no 8-bit grey has exactly
    /// 3:1. Both sides of the boundary are checked.
    @Test("the 3 to 1 boundary sits between grey 148 and grey 149")
    func lightBoundaryIsBetweenTwoGreys() {
        #expect(HexColor(hex: "#949494")?.isLight == false)
        #expect(HexColor(hex: "#959595")?.isLight == true)
    }

    /// Input: `#1E90FF` (3.24:1 against white). Expected: not light. Why: a mid blue above the boundary keeps white
    /// text above 3:1, so the note that warns about light colours does not show for it.
    @Test("a mid blue above the boundary is not light")
    func midBlueAboveTheBoundaryIsNotLight() {
        #expect(HexColor(hex: "#1E90FF")?.isLight == false)
    }
}
