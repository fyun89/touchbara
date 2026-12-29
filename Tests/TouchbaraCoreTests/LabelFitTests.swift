import CoreGraphics
import Testing

@testable import TouchbaraCore

/// What a bar button shows when its label does not fit the width it has: the symbol and the title, the symbol
/// alone, the title alone, or the title cut at its end. The rule is pure and reads measured widths only, so
/// these tests hold the order the four cases are chosen in: both together while they fit, the symbol dropped
/// before any title is cut, the title alone in the room the margins leave, and the cut title last.
@Suite("What a bar button shows in the width it has")
struct LabelFitTests {
    /// The rule with the numbers the app measures and lays out: a 14 pt symbol, 4 pt of space between the
    /// symbol and the title, and 6 pt of inner margin on each side, so every case names only what varies.
    /// For example, `fit(titleWidth: 20, hasSymbol: true, width: 38)` asks what a 38 pt button shows.
    private func fit(titleWidth: CGFloat, hasSymbol: Bool, width: CGFloat) -> LabelFit {
        LabelFit.choose(
            titleWidth: titleWidth, hasSymbol: hasSymbol, width: width, symbolWidth: 14, gap: 4, margin: 6)
    }

    /// One decision on one measurement: the title as measured, the symbol or no symbol, the button width,
    /// and the case the rule must choose for the three of them.
    struct Case: CustomStringConvertible, Sendable {
        /// The measured width of the whole title in points, 0 when the title is empty.
        let titleWidth: CGFloat
        /// Whether the item draws a symbol beside its title.
        let hasSymbol: Bool
        /// The width of the button in points, the space the label must fit into.
        let width: CGFloat
        /// The case the button must show.
        let expected: LabelFit

        /// The case as text, so a failing expectation names the measurement it failed on.
        var description: String { "\(titleWidth) pt title, symbol \(hasSymbol), \(width) pt wide" }
    }

    /// Seventeen measurements at the two ends of the button range, 38 pt and 214 pt, at every boundary of
    /// the rule and one point either side of it: the title beside its symbol, alone, cut, or the symbol
    /// alone for an empty title. With no symbol the title answers the whole width, so the no symbol rows sit
    /// together after the symbol rows.
    static let cases: [Case] = [
        Case(titleWidth: 20, hasSymbol: true, width: 38, expected: .symbolAndTitle),
        Case(titleWidth: 21, hasSymbol: true, width: 38, expected: .titleOnly),
        Case(titleWidth: 26, hasSymbol: true, width: 38, expected: .titleOnly),
        Case(titleWidth: 27, hasSymbol: true, width: 38, expected: .truncatedTitle),
        Case(titleWidth: 0, hasSymbol: true, width: 38, expected: .symbolOnly),
        Case(titleWidth: 0, hasSymbol: true, width: 214, expected: .symbolOnly),
        Case(titleWidth: 200, hasSymbol: true, width: 38, expected: .truncatedTitle),
        Case(titleWidth: 202, hasSymbol: true, width: 214, expected: .titleOnly),
        Case(titleWidth: 40, hasSymbol: true, width: 214, expected: .symbolAndTitle),
        Case(titleWidth: 20, hasSymbol: false, width: 38, expected: .titleOnly),
        Case(titleWidth: 26, hasSymbol: false, width: 38, expected: .titleOnly),
        Case(titleWidth: 27, hasSymbol: false, width: 38, expected: .titleOnly),
        Case(titleWidth: 38, hasSymbol: false, width: 38, expected: .titleOnly),
        Case(titleWidth: 39, hasSymbol: false, width: 38, expected: .truncatedTitle),
        Case(titleWidth: 210, hasSymbol: false, width: 214, expected: .titleOnly),
        Case(titleWidth: 215, hasSymbol: false, width: 214, expected: .truncatedTitle),
        Case(titleWidth: 0, hasSymbol: false, width: 38, expected: .titleOnly)
    ]

    @Test(
        "the symbol is kept when both fit, dropped before the title is cut and the cut comes last",
        arguments: LabelFitTests.cases)
    func theSymbolGoesBeforeTheTitleIsCut(_ item: Case) {
        // Input: 17 measurements at 38 pt and 214 pt, with and without a symbol. Expected: `.symbolAndTitle`
        // for 20 pt of title at 38 pt (20 + 14 + 4 = 38, the narrowest button, exactly today's formula) and
        // for 40 pt at 214 pt; `.titleOnly` for 21 pt at 38 pt (39 pt do not fit, and 21 pt is within the
        // 26 pt room, so the symbol is dropped rather than the title cut), and for a title of exactly the
        // room, 26 pt at 38 pt and 202 pt at 214 pt; with no symbol the title is `.titleOnly` while it fits
        // the whole width, 20, 26, 27 and 38 pt at 38 pt and 210 pt at 214 pt; `.symbolOnly` for an empty
        // title with a symbol at either width; `.truncatedTitle` for 27 pt at 38 pt, one point past the room,
        // and for a 200 pt title in the narrowest button; with no symbol, `.truncatedTitle` one point past
        // the whole width, 39 pt at 38 pt and 215 pt at 214 pt. Why: a button drops its symbol first and only
        // then cuts the title at its end, so a title that fits the room is never cut, a title with no symbol
        // is cut only past the whole width, and an empty title leaves the symbol as the whole label.
        let chosen = fit(titleWidth: item.titleWidth, hasSymbol: item.hasSymbol, width: item.width)
        #expect(chosen == item.expected)
    }

    @Test("a button no wider than its two margins cuts the title instead of trapping on a negative room")
    func aButtonNoWiderThanItsMarginsCutsTheTitle() {
        // Input: a 20 pt title, with and without a symbol, in buttons 0 pt, 12 pt and -20 pt wide, so the
        // two 6 pt margins take the whole width or more and the room is 0 or less. Expected:
        // `.truncatedTitle` all six times. Why: a hand-edited or shrinking width can leave a button with no
        // room at all, and the rule must answer with a case the bar can draw, never trap on a negative room.
        let widths: [CGFloat] = [0, 12, -20]
        for width in widths {
            #expect(fit(titleWidth: 20, hasSymbol: true, width: width) == .truncatedTitle)
            #expect(fit(titleWidth: 20, hasSymbol: false, width: width) == .truncatedTitle)
        }
    }
}
