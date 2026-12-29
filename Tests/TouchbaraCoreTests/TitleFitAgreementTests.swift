import CoreGraphics
import Testing

@testable import TouchbaraCore

/// Two Core rules decide whether a title fits beside its symbol: `LabelFit` keeps the symbol while the title,
/// the symbol and the gap fit the width, and `BarButtonUnit` draws the whole title while it fits beside the icon.
/// The bar needs the two to agree, because a symbol kept by one and a title cut by the other would show a cut
/// title beside its symbol. These tests walk the widths a bar button can have and hold the two
/// answers together.
@Suite("LabelFit's symbol choice and BarButtonUnit's whole-title rule agree")
struct TitleFitAgreementTests {
    /// The gap and the margin the bar draws with (`BarTheme.symbolGap` and `buttonContentMargin`), and the
    /// spacing of an ordinary button, whose margins shrink for a whole title.
    private static let gap: CGFloat = 4
    private static let margin: CGFloat = 6
    private static let ordinary = BarButtonUnit.Spacing(gap: gap, margin: margin, keepsMargins: false)

    /// The symbol widths the bar measures: a symbol set at 14 pt measures 16 to 20 pt, so 14, 16 and 20 pt are walked.
    private static let symbolWidths: [CGFloat] = [14, 16, 20]
    /// The titles walked, from 0.5 pt to 200 pt in half-point steps, and the button widths, from 38 pt to 214 pt in
    /// half-point steps, so that the whole points and the half points at each boundary are met.
    private static let titleWidths: [CGFloat] = Array(stride(from: CGFloat(0.5), through: 200, by: 0.5))
    private static let buttonWidths: [CGFloat] = Array(stride(from: CGFloat(38), through: 214, by: 0.5))

    /// Whether `LabelFit` keeps the symbol with the whole title beside it in a button `width` wide.
    private static func symbolKept(title: CGFloat, symbol: CGFloat, width: CGFloat) -> Bool {
        LabelFit.choose(
            titleWidth: title, hasSymbol: true, width: width, symbolWidth: symbol, gap: gap, margin: margin
        ) == .symbolAndTitle
    }

    /// Whether `BarButtonUnit` draws the whole title beside the symbol in a button `width` wide.
    private static func wholeTitleFits(title: CGFloat, symbol: CGFloat, width: CGFloat) -> Bool {
        BarButtonUnit.titleFits(
            naturalTitleWidth: title, iconWidth: symbol, buttonWidth: width, spacing: ordinary)
    }

    @Test(
        "LabelFit keeps the symbol exactly when BarButtonUnit draws the whole title beside it, at every width"
    )
    func symbolKeptExactlyWhenTheWholeTitleFitsBesideIt() {
        // Input: titles of 0.5 to 200 pt, symbols of 14, 16 and 20 pt, and buttons of 38 to 214 pt, in half-point
        // steps. Expected: at every combination the two rules give the same answer, and the walk reaches both
        // answers. Why: the rule is written in two files, and if one changes alone the bar would keep a symbol beside
        // a title that BarButtonUnit then cuts at its end.
        var mismatches: [String] = []
        var fitCount = 0
        var cutCount = 0
        for symbol in Self.symbolWidths {
            for title in Self.titleWidths {
                for width in Self.buttonWidths {
                    let kept = Self.symbolKept(title: title, symbol: symbol, width: width)
                    let whole = Self.wholeTitleFits(title: title, symbol: symbol, width: width)
                    if whole { fitCount += 1 } else { cutCount += 1 }
                    if kept != whole {
                        mismatches.append("title \(title), symbol \(symbol), button \(width)")
                    }
                }
            }
        }
        let first = mismatches.first ?? "none"
        #expect(
            mismatches.isEmpty, "the two rules disagree at \(mismatches.count) widths, the first at \(first)")
        #expect(
            fitCount > 0 && cutCount > 0, "the walk must reach both the fitting and the not fitting widths")
    }
}
