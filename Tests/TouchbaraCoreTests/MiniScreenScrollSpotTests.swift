import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The panel used by the spot cases, in top-left global points: (1000, 100, 200, 600).
private let testPanel = CGRect(x: 1000, y: 100, width: 200, height: 600)

/// The display the size of the built-in screen. It is the target window and the display in most cases.
private let testScreen = CGRect(x: 0, y: 0, width: 1736, height: 1133)

/// Runs the choice for one case. The target is the whole screen, the display is the screen, and nothing covers the
/// spot unless the case says so.
private func choose(
    _ spot: CGPoint, target: CGRect = testScreen, panel: CGRect? = testPanel,
    displays: [CGRect] = [testScreen], isCovered: (CGPoint) -> Bool = { _ in false }
) -> CGPoint? {
    MiniScreenScrollSpot.choose(
        spot: spot, target: target, panel: panel, displays: displays, isCovered: isCovered)
}

/// The spot a swipe scrolls at (`MiniScreenScrollSpot.choose`), one case for each row of the F7 contract. The panel is
/// (1000, 100, 200, 600), so its excluded area, grown by the 8 point margin, is (992, 92, 216, 616): it runs from x
/// 992 to x 1208 and from y 92 to y 708, and its edges count as inside. The four candidates lie one whole point
/// beyond those edges: x 991 (left), y 91 (above), x 1209 (right) and y 709 (below). Each case passes its own
/// geometry and its own cover test. Nothing here posts, raises or reads a window.
@Suite("mini screen scroll spot choice")
struct MiniScreenScrollSpotTests {
    @Test("the margin is 8 points")
    func marginIsEightPoints() {
        // Input: the margin constant. Expected: 8 points. Why: the excluded area and every case below use it.
        #expect(MiniScreenScrollSpot.panelMargin == 8)
    }

    @Test("a spot near the area's left edge moves to the left candidate when that is nearest")
    func leftCandidateIsNearest() {
        // Input: the spot (995, 400), 4 points inside the left edge. Expected: (991, 400). Why: the left candidate
        // is 4 points away, and the others are 214 points or more away.
        #expect(choose(CGPoint(x: 995, y: 400)) == CGPoint(x: 991, y: 400))
    }

    @Test("a spot near the area's right edge moves to the right candidate when that is nearest")
    func rightCandidateIsNearest() {
        // Input: the spot (1205, 400), 3 points inside the right edge. Expected: (1209, 400). Why: the right
        // candidate is 4 points away, and the left one is 214 points away.
        #expect(choose(CGPoint(x: 1205, y: 400)) == CGPoint(x: 1209, y: 400))
    }

    @Test("a spot near the area's top edge moves to the above candidate when that is nearest")
    func aboveCandidateIsNearest() {
        // Input: the spot (1000, 95), 3 points inside the top edge. Expected: (1000, 91). Why: the above
        // candidate is 4 points away, and the left one is 9 points away.
        #expect(choose(CGPoint(x: 1000, y: 95)) == CGPoint(x: 1000, y: 91))
    }

    @Test("a spot near the area's bottom edge moves to the below candidate when that is nearest")
    func belowCandidateIsNearest() {
        // Input: the spot (1000, 705), 3 points inside the bottom edge. Expected: (1000, 709). Why: the below
        // candidate is 4 points away, and the left one is 9 points away.
        #expect(choose(CGPoint(x: 1000, y: 705)) == CGPoint(x: 1000, y: 709))
    }

    @Test("a spot exactly 8 points above the panel is inside the area, so it moves out")
    func aSpotEightPointsAboveThePanelMovesOut() {
        // Input: the spot (1000, 92), on the top edge of the area, 8 points above the panel. Expected: (1000, 91).
        // Why: the area's edge counts as inside, so this spot moves. A margin of 7 would keep it at (1000, 92).
        #expect(choose(CGPoint(x: 1000, y: 92)) == CGPoint(x: 1000, y: 91))
    }

    @Test("a spot 9 points above the panel is outside the area, so it stays")
    func aSpotNinePointsAboveThePanelIsKept() {
        // Input: the spot (1000, 91), 9 points above the panel. Expected: (1000, 91), the spot itself. Why: a
        // margin of 9 would move it to (1000, 90), so this case pins the margin at 8.
        #expect(choose(CGPoint(x: 1000, y: 91)) == CGPoint(x: 1000, y: 91))
    }

    @Test("a spot exactly 8 points left of the panel is inside the area, so it moves out")
    func aSpotEightPointsLeftOfThePanelMovesOut() {
        // Input: the spot (992, 400), on the left edge of the area, 8 points left of the panel. Expected:
        // (991, 400). Why: the area's edge counts as inside, so this spot moves.
        #expect(choose(CGPoint(x: 992, y: 400)) == CGPoint(x: 991, y: 400))
    }

    @Test("a spot outside the area is kept when nothing covers it")
    func aSpotOutsideTheAreaIsKept() {
        // Input: the spot (500, 300), far from the panel and uncovered. Expected: (500, 300). Why: a spot outside
        // the area is kept as it is.
        #expect(choose(CGPoint(x: 500, y: 300)) == CGPoint(x: 500, y: 300))
    }

    @Test("a spot outside the area is nil when a window covers it")
    func aSpotOutsideTheAreaIsNilWhenCovered() {
        // Input: the spot (500, 300), far from the panel, covered by a window. Expected: nil, so nothing scrolls.
        // Why: the cover rule still applies to a spot outside the area.
        #expect(choose(CGPoint(x: 500, y: 300), isCovered: { _ in true }) == nil)
    }

    @Test("a spot inside the area is kept when there is no panel")
    func aSpotInsideTheAreaIsKeptWithNoPanel() {
        // Input: the spot (1000, 400), with no panel frame. Expected: (1000, 400). Why: with no panel there is no
        // area to keep clear, so only the cover rule applies.
        #expect(choose(CGPoint(x: 1000, y: 400), panel: nil) == CGPoint(x: 1000, y: 400))
    }

    @Test("a candidate must lie inside the target window")
    func aCandidateMustLieInsideTheWindow() {
        // Input: the target window (1000, 0, 200, 200), and the spot (1100, 150) inside the area. Expected:
        // (1100, 91), the only candidate inside that window. Why: the left candidate (x 991), the right one (x 1209)
        // and the below one (y 709) all lie outside it.
        let window = CGRect(x: 1000, y: 0, width: 200, height: 200)
        #expect(choose(CGPoint(x: 1100, y: 150), target: window) == CGPoint(x: 1100, y: 91))
    }

    @Test("with no candidate inside the target window, the spot is nil")
    func noCandidateInsideTheWindowGivesNil() {
        // Input: the target window (1050, 200, 100, 100), and the spot (1100, 250) inside the area. Expected: nil.
        // Why: every candidate lies outside that window, so no free spot exists and nothing scrolls.
        let window = CGRect(x: 1050, y: 200, width: 100, height: 100)
        #expect(choose(CGPoint(x: 1100, y: 250), target: window) == nil)
    }

    @Test("a candidate covered by a window is not kept, so the next nearest one wins")
    func aCoveredCandidateIsNotKept() {
        // Input: the spot (1000, 95), and the left candidate column x 991 is covered. Expected: (1000, 91), the
        // above candidate. Why: a covered candidate is dropped, and the nearest kept one wins.
        #expect(choose(CGPoint(x: 1000, y: 95), isCovered: { $0.x == 991 }) == CGPoint(x: 1000, y: 91))
    }

    @Test("a menu bar covering the above candidate leaves the left one to win")
    func aMenuBarCoveringTheAboveCandidateLeavesTheLeftOne() {
        // Input: the panel at (1000, 30, 200, 600), so the area starts at y 22, the spot (1050, 40), and every
        // point above y 24 is covered by the menu bar. Expected: (991, 40), the left candidate. Why: the above
        // candidate (y 21) is covered, and the left one is nearest of the rest (59 points).
        let panelUnderMenuBar = CGRect(x: 1000, y: 30, width: 200, height: 600)
        let result = choose(
            CGPoint(x: 1050, y: 40), panel: panelUnderMenuBar, isCovered: { $0.y < 24 })
        #expect(result == CGPoint(x: 991, y: 40))
    }

    @Test("a panel flush with the display's left edge drops its off-display left candidate")
    func aLeftCandidateOffTheDisplayIsDropped() {
        // Input: the panel at (0, 100, 200, 600), so the area starts at x -8, and the spot (4, 400). Expected:
        // (209, 400), the right candidate. Why: the left candidate (x -9) lies off the display, so the right one
        // is the nearest kept.
        let flushLeft = CGRect(x: 0, y: 100, width: 200, height: 600)
        #expect(choose(CGPoint(x: 4, y: 400), panel: flushLeft) == CGPoint(x: 209, y: 400))
    }

    @Test("a panel flush with the display's right edge drops its off-display right candidate")
    func aRightCandidateOffTheDisplayIsDropped() {
        // Input: the panel at (1536, 100, 200, 600), flush with the right edge at x 1736, and the spot (1740, 400).
        // Expected: (1527, 400), the left candidate. Why: the right candidate (x 1745) lies off the display, so the
        // left one wins at 213 points, where the right one would have been 5 points away.
        let flushRight = CGRect(x: 1536, y: 100, width: 200, height: 600)
        #expect(choose(CGPoint(x: 1740, y: 400), panel: flushRight) == CGPoint(x: 1527, y: 400))
    }

    @Test("a target taller than the display still drops an above candidate off the display")
    func aCandidateOffTheDisplayIsDroppedInsideATallWindow() {
        // Input: the target (0, -200, 1736, 1400), which holds y -9, and the panel at (1000, 0, 200, 600), so the
        // area starts at y -8, and the spot (1050, 1). Expected: (991, 1), the left candidate. Why: the above
        // candidate (1050, -9) lies inside the window but off the display, so it is dropped though it is nearer.
        let tall = CGRect(x: 0, y: -200, width: 1736, height: 1400)
        let panelAtTop = CGRect(x: 1000, y: 0, width: 200, height: 600)
        #expect(choose(CGPoint(x: 1050, y: 1), target: tall, panel: panelAtTop) == CGPoint(x: 991, y: 1))
    }

    @Test("a tie between the left and above candidates goes to the left one")
    func aTieGoesToTheLeftCandidateBeforeTheAbove() {
        // Input: the spot (1000, 100), 9 points from both the left and the above candidate. Expected: (991, 100).
        // Why: ties are broken in the order left, above, right, below.
        #expect(choose(CGPoint(x: 1000, y: 100)) == CGPoint(x: 991, y: 100))
    }

    @Test("a tie between the above and right candidates goes to the above one")
    func aTieGoesToTheAboveCandidateBeforeTheRight() {
        // Input: the spot (1200, 100), 9 points from both the above and the right candidate. Expected: (1200, 91).
        // Why: ties are broken in the order left, above, right, below.
        #expect(choose(CGPoint(x: 1200, y: 100)) == CGPoint(x: 1200, y: 91))
    }

    @Test("a tie between the right and below candidates goes to the right one")
    func aTieGoesToTheRightCandidateBeforeTheBelow() {
        // Input: the spot (1200, 700), 9 points from both the right and the below candidate. Expected: (1209, 700).
        // Why: ties are broken in the order left, above, right, below.
        #expect(choose(CGPoint(x: 1200, y: 700)) == CGPoint(x: 1209, y: 700))
    }

    @Test("when every candidate is covered, the spot is nil and nothing scrolls")
    func noCandidateKeptGivesNil() {
        // Input: the spot (1000, 400) inside the area, uncovered itself, with all four candidates covered.
        // Expected: nil. Why: no free spot is left, so the swipe scrolls nothing.
        let spot = CGPoint(x: 1000, y: 400)
        #expect(choose(spot, isCovered: { $0 != spot }) == nil)
    }

    @Test("a fractional spot inside the area moves, and the result is rounded to whole points")
    func aFractionalSpotInsideTheAreaRoundsToWholePoints() {
        // Input: the spot (995.4, 400.6), inside the area. Expected: (991, 401). Why: the left candidate keeps the
        // spot's other coordinate, 400.6, and the result is rounded to whole points.
        #expect(choose(CGPoint(x: 995.4, y: 400.6)) == CGPoint(x: 991, y: 401))
    }

    @Test("a fractional spot outside the area is rounded to whole points too")
    func aFractionalSpotOutsideTheAreaRoundsToWholePoints() {
        // Input: the spot (500.4, 300.6), outside the area and uncovered. Expected: (500, 301). Why: the rounding
        // applies to every result, not only to a moved spot.
        #expect(choose(CGPoint(x: 500.4, y: 300.6)) == CGPoint(x: 500, y: 301))
    }
}
