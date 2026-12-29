import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The badged version of the agreement walk in `TitleFitAgreementTests`. An app button with a badge has the badge's
/// room (14 points) taken off its width, so the bar gives `LabelFit` the button width less that room. With that width,
/// `LabelFit` must keep the symbol exactly when `BarButtonUnit` draws the whole title beside it, so a badged button
/// never shows a title cut beside its symbol.
@Suite("LabelFit and BarButtonUnit agree with the app badge room")
struct TitleFitBadgeRoomAgreementTests {
    /// The gap and the margin the bar draws with, and the room of the app badge: a 10 point badge and the 4 point gap.
    private static let gap: CGFloat = 4
    private static let margin: CGFloat = 6
    private static let badgeRoom: CGFloat = 14
    private static let badged = BarButtonUnit.Spacing(
        gap: gap, margin: margin, keepsMargins: false, badgeRoom: badgeRoom)

    /// The symbol widths the bar measures, 14, 16 and 20 points, as in the walk without a badge.
    private static let symbolWidths: [CGFloat] = [14, 16, 20]
    /// The titles walked, from 0.5 pt to 200 pt in half-point steps, and the button widths, from 38 pt to 214 pt in
    /// half-point steps.
    private static let titleWidths: [CGFloat] = Array(stride(from: CGFloat(0.5), through: 200, by: 0.5))
    private static let buttonWidths: [CGFloat] = Array(stride(from: CGFloat(38), through: 214, by: 0.5))

    /// Whether `LabelFit` keeps the symbol with the whole title, given the width the bar leaves for the label: the
    /// button width less the badge room.
    private static func symbolKept(title: CGFloat, symbol: CGFloat, buttonWidth: CGFloat) -> Bool {
        LabelFit.choose(
            titleWidth: title, hasSymbol: true, width: buttonWidth - badgeRoom, symbolWidth: symbol, gap: gap,
            margin: margin) == .symbolAndTitle
    }

    /// Whether `BarButtonUnit` draws the whole title beside the symbol in a button `buttonWidth` wide, badge room kept.
    private static func wholeTitleFits(title: CGFloat, symbol: CGFloat, buttonWidth: CGFloat) -> Bool {
        BarButtonUnit.titleFits(
            naturalTitleWidth: title, iconWidth: symbol, buttonWidth: buttonWidth, spacing: badged)
    }

    /// Input: titles of 0.5 to 200 pt, symbols of 14, 16 and 20 pt, and buttons of 38 to 214 pt, in half-point steps,
    /// with the badge room of 14 points taken off each button for `LabelFit`. Expected: at every combination the two
    /// rules give the same answer, and the walk reaches both the fitting and the not fitting widths. Why: the two rules
    /// are written in two files, and if the badge room reached only one of them the badged bar would keep a symbol
    /// beside a title that `BarButtonUnit` cuts at its end.
    @Test("with the badge room, LabelFit keeps the symbol exactly when the whole title fits beside it")
    func symbolKeptExactlyWhenTheWholeTitleFitsWithTheBadgeRoom() {
        var mismatches: [String] = []
        var fitCount = 0
        var cutCount = 0
        for symbol in Self.symbolWidths {
            for title in Self.titleWidths {
                for width in Self.buttonWidths {
                    let kept = Self.symbolKept(title: title, symbol: symbol, buttonWidth: width)
                    let whole = Self.wholeTitleFits(title: title, symbol: symbol, buttonWidth: width)
                    if whole { fitCount += 1 } else { cutCount += 1 }
                    if kept != whole {
                        mismatches.append("title \(title), symbol \(symbol), button \(width)")
                    }
                }
            }
        }
        let first = mismatches.first ?? "none"
        #expect(
            mismatches.isEmpty,
            "the two rules disagree at \(mismatches.count) widths with the badge room, the first at \(first)")
        #expect(
            fitCount > 0 && cutCount > 0, "the walk must reach both the fitting and the not fitting widths")
    }
}
