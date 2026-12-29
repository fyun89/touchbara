import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The edit-mode grid: the faint vertical slats the bar draws in edit mode, one at the start of every grid
/// unit, and the ink those slats take on the bar ground. A slat is a guide for the eye, not a snap grid, so
/// these tests only say where each slat is and which ink it takes, and one of them checks that a grid width
/// starts on a slat.
@Suite("Grid slats")
struct GridSlatsTests {
    @Test("the first slat is at the leading inset and each next slat is one grid unit further")
    func firstSlatAtTheLeadingInsetWithOneUnitPitch() {
        // Input: a bar 1085 points wide, with the default edge inset (14) and the default unit (22 points,
        // the 16 point spacer plus the 6 point gap after it). Expected: the first slat at 14, the second at
        // 14 + 22 = 36, and every neighbouring pair exactly 22 points apart. Why: a slat marks the start of
        // each grid unit, so an item that begins a unit begins on a slat.
        let slats = GridSlats.positions(barWidth: 1085)
        #expect(Array(slats.prefix(2)) == [14, 36])
        for (earlier, later) in zip(slats, slats.dropFirst()) {
            #expect(later - earlier == 22)
        }
    }

    @Test("a 1085 point bar holds 49 slats, the last one at 1070")
    func barOf1085Holds49Slats() {
        // Input: a bar 1085 points wide, the width measured on the development Mac. Expected: 49 slats, the
        // last at 14 + 48 * 22 = 1070. Why: the trailing inset line is 1085 - 14 = 1071, so a slat at 1070 is
        // the last one kept, because the next slat, 1092, is past it.
        let slats = GridSlats.positions(barWidth: 1085)
        #expect(slats.count == 49)
        #expect(slats.last == 1070)
    }

    @Test("a 1002 point bar holds 45 slats, the last one at 982")
    func barOf1002Holds45Slats() {
        // Input: a bar 1002 points wide. Expected: 45 slats, the last at 14 + 44 * 22 = 982. Why: the
        // trailing inset line is 1002 - 14 = 988, which the slat at 982 reaches and the next slat, 1004, does
        // not.
        let slats = GridSlats.positions(barWidth: 1002)
        #expect(slats.count == 45)
        #expect(slats.last == 982)
    }

    @Test("a bar whose width is not a multiple of 22 keeps every slat up to the trailing inset")
    func barOf1034Holds46Slats() {
        // Input: a bar 1034 points wide, which is the width the whole function-key row needs and is not a
        // multiple of 22. Expected: 46 slats, the last at 14 + 45 * 22 = 1004. Why: the trailing inset line
        // is 1034 - 14 = 1020, which 1004 reaches and the next slat, 1026, does not.
        let slats = GridSlats.positions(barWidth: 1034)
        #expect(slats.count == 46)
        #expect(slats.last == 1004)
    }

    @Test("a slat that falls exactly on the trailing inset is kept")
    func slatOnTheTrailingInsetIsKept() {
        // Input: a bar 94 points wide. Expected: [14, 36, 58, 80]. Why: 80 is exactly 94 - 14, so a slat that
        // lands on the trailing inset line is kept, because the bound is "x <= barWidth - edgeInset" and not
        // a strict one.
        #expect(GridSlats.positions(barWidth: 94) == [14, 36, 58, 80])
    }

    @Test("no slat sits below the leading inset or past the trailing inset")
    func slatsStayBetweenTheTwoInsets() {
        // Input: bars 28, 500, 1002 and 1085 points wide. Expected: every slat at x >= 14 and at x <= width -
        // 14. Why: the row is kept inside the two insets, where the rounded display corners sit, so a slat
        // outside them would draw over a corner or leave the row.
        for width in [CGFloat(28), 500, 1002, 1085] {
            for slat in GridSlats.positions(barWidth: width) {
                #expect(slat >= BarMargins.edgeInset, "the slat at \(slat) in a bar \(width) wide")
                #expect(slat <= width - BarMargins.edgeInset, "the slat at \(slat) in a bar \(width) wide")
            }
        }
    }

    @Test("a bar as wide as the two insets holds only the slat at the leading inset")
    func barAsWideAsTheInsetsHoldsOneSlat() {
        // Input: a bar 28 points wide, which is exactly 14 + 14. Expected: [14]. Why: the leading inset is
        // the start of the first unit, so it is a slat, and the next one, 36, is past the trailing inset
        // line.
        #expect(GridSlats.positions(barWidth: 28) == [14])
    }

    @Test("a bar too narrow for the two insets holds no slats")
    func barNarrowerThanTheTwoInsetsHoldsNoSlats() {
        // Inputs: bars 27 points wide, 0 wide, and 100 points wide the wrong way round. Expected: no slats
        // for each. Why: there is no room left between the insets, so there is no unit to mark, and a caller
        // need not guard the drawing itself.
        #expect(GridSlats.positions(barWidth: 27).isEmpty)
        #expect(GridSlats.positions(barWidth: 0).isEmpty)
        #expect(GridSlats.positions(barWidth: -100).isEmpty)
    }

    @Test("a bar of infinite or undefined width and a unit of zero or less give no slats and never trap")
    func degenerateInputGivesNoSlats() {
        // Inputs: a bar of infinite width, a bar of undefined (nan) width, and bars 1085 points wide with a
        // unit of 0 and of -22. Expected: no slats for each, with no trap and no endless walk. Why: an
        // infinite width would walk on for ever, a nan width makes every comparison false, and a unit of 0 or
        // less never passes the last inset.
        #expect(GridSlats.positions(barWidth: .infinity).isEmpty)
        #expect(GridSlats.positions(barWidth: .nan).isEmpty)
        #expect(GridSlats.positions(barWidth: 1085, unit: 0).isEmpty)
        #expect(GridSlats.positions(barWidth: 1085, unit: -22).isEmpty)
    }

    @Test("a custom edge inset and unit are honoured instead of the defaults")
    func customInsetAndUnitAreHonoured() {
        // Input: a bar 100 points wide, an edge inset of 10 and a unit of 20. Expected: [10, 30, 50, 70, 90].
        // Why: a bar can be drawn with margins of its own, and 90 is exactly 100 - 10, so the slat on the
        // trailing inset is kept with these values as well.
        #expect(GridSlats.positions(barWidth: 100, edgeInset: 10, unit: 20) == [10, 30, 50, 70, 90])
    }

    @Test("the default button widths start on slats")
    func defaultButtonWidthsStartOnSlats() {
        // Input: three buttons of the default fixed width 60, laid out in a 400 point bar with the bar
        // margins (gap 6, edge inset 14) and no group switch. Expected: the placements at x 14, 14 + 60 + 6 =
        // 80 and 80 + 66 = 146, each of them a slat of the 400 point bar (14, 36, 58, 80, ..., 146, ...), and
        // nothing dropped. Why: every grid width is a whole number of units less one gap, so an item edge
        // lands on a slat. The 240 point slider and the 148 point switch are off the grid by design and are
        // not tested here.
        let items = [
            EditFixtures.button("a", width: 60),
            EditFixtures.button("b", width: 60),
            EditFixtures.button("c", width: 60)
        ]
        let result = LayoutEngine.layout(
            items, width: 400, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset, switchWidth: nil)
        let slats = GridSlats.positions(barWidth: 400)
        #expect(result.dropped == 0)
        #expect(result.placements.map(\.x) == [14, 80, 146])
        for placement in result.placements {
            #expect(slats.contains(placement.x), "the item at x \(placement.x) is not on a slat")
        }
    }

    @Test("the ink is white on a dark ground")
    func inkIsWhiteOnADarkGround() throws {
        // Inputs: the grounds #000000 (black), #383838 and #808080, each one not light, because white text on
        // it keeps above 3:1 contrast. Expected: .white for each. Why: white ink is what stays readable on a
        // dark ground, and grey 128 sits above the 3:1 boundary at 3.95:1.
        for text in ["#000000", "#383838", "#808080"] {
            let ground = try #require(HexColor(hex: text), "\(text)")
            #expect(GridSlats.ink(onGround: ground) == .white, "\(text)")
        }
    }

    @Test("the ink is black on a light ground")
    func inkIsBlackOnALightGround() throws {
        // Inputs: the grounds #FFFFFF (white, 1:1 against white text) and #D0D0D0 (grey 208, 1.54:1).
        // Expected: .black for each. Why: black ink is what stays readable on a light ground, and both sit
        // below the 3:1 boundary.
        for text in ["#FFFFFF", "#D0D0D0"] {
            let ground = try #require(HexColor(hex: text), "\(text)")
            #expect(GridSlats.ink(onGround: ground) == .black, "\(text)")
        }
    }

    @Test("the ink is black exactly when the ground is light")
    func inkIsBlackExactlyWhenTheGroundIsLight() throws {
        // Inputs: the five grounds #000000, #383838, #808080, #FFFFFF and #D0D0D0. Expected: for each one,
        // "ink(onGround:) == .black" says the same as "isLight". Why: the slats read lightness in the one
        // place that owns it (HexColor.isLight), so the ink follows that rule instead of holding its own
        // second opinion.
        let texts = ["#000000", "#383838", "#808080", "#FFFFFF", "#D0D0D0"]
        for text in texts {
            let ground = try #require(HexColor(hex: text), "\(text)")
            #expect((GridSlats.ink(onGround: ground) == .black) == ground.isLight, "\(text)")
        }
    }
}
