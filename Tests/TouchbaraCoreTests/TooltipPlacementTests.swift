import CoreGraphics
import Testing

@testable import TouchbaraCore

/// Where a tooltip goes on the screen: centred above its anchor with the gap between them, below the anchor when
/// there is no room above, and always inside the visible frame. The rectangles have their origin at the bottom
/// left, as AppKit's screen does. Each case states its input and the rectangle the rule gives.
@Suite("Where a tooltip goes at the bar's scale")
struct TooltipPlacementTests {
    /// The visible frame of a 1000 by 800 point screen, from the origin.
    private static let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)

    /// Whether two rectangles agree to within a millionth of a point on each edge, so a scaled gap passes.
    private static func isClose(_ rect: CGRect, _ expected: CGRect) -> Bool {
        abs(rect.minX - expected.minX) < 0.000_001 && abs(rect.minY - expected.minY) < 0.000_001
            && abs(rect.width - expected.width) < 0.000_001 && abs(rect.height - expected.height) < 0.000_001
    }

    @Test("a tooltip with room above its anchor is centred on it, one gap above")
    func centredAboveWithRoom() {
        // Input: an anchor 200 by 30 at x 400, y 100, so its top edge is at 130; a tooltip 100 by 26; a gap
        // of 4. Expected: x 450, the centre 500 less half the width 50; y 134, the top edge 130 plus the gap.
        let anchor = CGRect(x: 400, y: 100, width: 200, height: 30)
        let frame = TooltipPlacement.frame(
            above: anchor, size: CGSize(width: 100, height: 26), gap: 4, in: TooltipPlacementTests.screen)
        #expect(frame == CGRect(x: 450, y: 134, width: 100, height: 26))
    }

    @Test("a tooltip for a button at the right edge is kept on the screen")
    func keptInsideRightEdge() {
        // Input: an anchor 40 by 30 at x 950, so its centre is at 970; a tooltip 100 wide. Expected: x 900,
        // since centring would run past the right edge at 1000, so the tooltip's right edge sits on it.
        let anchor = CGRect(x: 950, y: 100, width: 40, height: 30)
        let frame = TooltipPlacement.frame(
            above: anchor, size: CGSize(width: 100, height: 26), gap: 4, in: TooltipPlacementTests.screen)
        #expect(frame == CGRect(x: 900, y: 134, width: 100, height: 26))
    }

    @Test("a tooltip for a button at the left edge is kept on the screen")
    func keptInsideLeftEdge() {
        // Input: an anchor 20 wide at x 0, so its centre is at 10; a tooltip 100 wide. Expected: x 0, since
        // centring would run past the left edge, so the tooltip's left edge sits on it.
        let anchor = CGRect(x: 0, y: 100, width: 20, height: 30)
        let frame = TooltipPlacement.frame(
            above: anchor, size: CGSize(width: 100, height: 26), gap: 4, in: TooltipPlacementTests.screen)
        #expect(frame == CGRect(x: 0, y: 134, width: 100, height: 26))
    }

    @Test("a tooltip with no room above its anchor goes below it, one gap under")
    func belowWithoutRoomAbove() {
        // Input: an anchor 200 by 30 at x 400, y 770, so its top edge is at 800, the top of the screen; a
        // tooltip 100 by 26; a gap of 4. Expected: y 740, the bottom edge 770 less the gap 4 and the height 26,
        // so the tooltip sits under the button.
        let anchor = CGRect(x: 400, y: 770, width: 200, height: 30)
        let frame = TooltipPlacement.frame(
            above: anchor, size: CGSize(width: 100, height: 26), gap: 4, in: TooltipPlacementTests.screen)
        #expect(frame == CGRect(x: 450, y: 740, width: 100, height: 26))
    }

    @Test("a tooltip wider than the screen is narrowed to the screen's width")
    func narrowedToScreenWidth() {
        // Input: the anchor of the first case and a tooltip 1200 wide. Expected: width 1000, the screen's
        // width, and x 0, so the whole tooltip is on the screen.
        let anchor = CGRect(x: 400, y: 100, width: 200, height: 30)
        let frame = TooltipPlacement.frame(
            above: anchor, size: CGSize(width: 1200, height: 26), gap: 4, in: TooltipPlacementTests.screen)
        #expect(frame == CGRect(x: 0, y: 134, width: 1000, height: 26))
    }

    @Test("the gap is the one given, so a 0.85 gap of 3.4 puts the tooltip 3.4 points above the button")
    func scaledGapIsUsed() {
        // Input: the anchor of the first case and a gap of 3.4, which is 4 times 0.85. Expected: y 133.4, the
        // top edge 130 plus 3.4.
        let anchor = CGRect(x: 400, y: 100, width: 200, height: 30)
        let frame = TooltipPlacement.frame(
            above: anchor, size: CGSize(width: 100, height: 26), gap: 3.4, in: TooltipPlacementTests.screen)
        #expect(TooltipPlacementTests.isClose(frame, CGRect(x: 450, y: 133.4, width: 100, height: 26)))
    }
}
