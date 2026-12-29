import CoreGraphics
import Testing

@testable import TouchbaraCore

/// Where the group picker goes beside its switch button: above the button when the display has room there, below
/// it when it does not, with its right edge on the button's right edge and inside the display's width. The
/// rectangles are top-left global, so a smaller y is higher on the screen. Each case states its input and the
/// rectangle the rule gives.
@Suite("Where the group picker goes beside its switch button")
struct BarGroupPickerPlacementTests {
    /// The display of a 1000 by 800 point screen, whose top edge is at y 0.
    private static let display = CGRect(x: 0, y: 0, width: 1000, height: 800)

    /// The switch button at x 600, y 300, 40 points wide and 30 high: its right edge is at 640, its top at 300.
    private static let button = CGRect(x: 600, y: 300, width: 40, height: 30)

    /// Whether two rectangles agree to within a millionth of a point on each edge, so a scaled gap passes.
    private static func isClose(_ rect: CGRect, _ expected: CGRect) -> Bool {
        abs(rect.minX - expected.minX) < 0.000_001 && abs(rect.minY - expected.minY) < 0.000_001
            && abs(rect.width - expected.width) < 0.000_001 && abs(rect.height - expected.height) < 0.000_001
    }

    @Test("a picker with room above the button sits above it, its right edge on the button's")
    func aboveTheButtonWithRoom() {
        // Input: a picker 200 by 50, a gap of 6, the button above. Expected: x 440, the button's right edge
        // 640 less the width 200; y 244, the button's top 300 less the gap 6 and the height 50.
        let frame = BarGroupPickerPlacement.frame(
            size: CGSize(width: 200, height: 50), anchor: BarGroupPickerPlacementTests.button,
            display: BarGroupPickerPlacementTests.display, gap: 6)
        #expect(frame == CGRect(x: 440, y: 244, width: 200, height: 50))
    }

    @Test("with no room above the button it sits below it, one gap under")
    func belowTheButtonWithoutRoomAbove() {
        // Input: the same picker, with the button at y 10, so its top edge is at 10 and a picker above would
        // start at -46. Expected: y 46, the button's bottom edge 40 plus the gap 6.
        let button = CGRect(x: 600, y: 10, width: 40, height: 30)
        let frame = BarGroupPickerPlacement.frame(
            size: CGSize(width: 200, height: 50), anchor: button,
            display: BarGroupPickerPlacementTests.display, gap: 6)
        #expect(frame == CGRect(x: 440, y: 46, width: 200, height: 50))
    }

    @Test("a picker that exactly touches the display's top edge still sits above the button")
    func touchingTheTopEdgeStillFits() {
        // Input: a button at y 56, so a picker 50 high and a gap of 6 above it would start at exactly 0, the
        // display's top edge. Expected: y 0. The room is counted inclusively, so the picker stays above.
        let button = CGRect(x: 600, y: 56, width: 40, height: 30)
        let frame = BarGroupPickerPlacement.frame(
            size: CGSize(width: 200, height: 50), anchor: button,
            display: BarGroupPickerPlacementTests.display, gap: 6)
        #expect(frame == CGRect(x: 440, y: 0, width: 200, height: 50))
    }

    @Test("a picker for a button at the right edge stays inside the display")
    func keptInsideRightEdge() {
        // Input: a button at x 960, so its right edge is at 1000, and a picker 200 wide. Expected: x 800, the
        // display's right edge 1000 less the width 200, so the picker ends on the display's edge.
        let button = CGRect(x: 960, y: 300, width: 40, height: 30)
        let frame = BarGroupPickerPlacement.frame(
            size: CGSize(width: 200, height: 50), anchor: button,
            display: BarGroupPickerPlacementTests.display, gap: 6)
        #expect(frame == CGRect(x: 800, y: 244, width: 200, height: 50))
    }

    @Test("a picker wider than the display is narrowed to the display's width")
    func narrowedToDisplayWidth() {
        // Input: a picker 1200 wide and 50 high on a display 1000 wide. Expected: width 1000 and x 0, so it
        // fills the display's width.
        let frame = BarGroupPickerPlacement.frame(
            size: CGSize(width: 1200, height: 50), anchor: BarGroupPickerPlacementTests.button,
            display: BarGroupPickerPlacementTests.display, gap: 6)
        #expect(frame == CGRect(x: 0, y: 244, width: 1000, height: 50))
    }

    @Test("the gap is the one given, so a 0.85 gap of 3.4 puts the picker 3.4 points above the button")
    func scaledGapIsUsed() {
        // Input: a picker 200 by 50 with a gap of 3.4, which is 4 times 0.85, above the button. Expected: y
        // 246.6, the top edge 300 less 3.4 and 50.
        let frame = BarGroupPickerPlacement.frame(
            size: CGSize(width: 200, height: 50), anchor: BarGroupPickerPlacementTests.button,
            display: BarGroupPickerPlacementTests.display, gap: 3.4)
        #expect(BarGroupPickerPlacementTests.isClose(frame, CGRect(x: 440, y: 246.6, width: 200, height: 50)))
    }
}
