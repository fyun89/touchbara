import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The edit popup at the bar's scale: its frame above or below the bar, the size its host is laid out at, and the
/// height of its tile row. The bar's natural height and the popup's chrome are passed in, so the rule holds without
/// the theme. Each case states its input and the number the rule gives, so every number can be checked by hand.
@Suite("The edit popup's frame and host size at the bar's scale")
struct EditPopupScaleTests {
    /// A screen 1512 by 982 points, whose top edge is at y 0, so a smaller y is higher on the screen.
    private static let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)

    /// A bar row 1512 points wide and 30 points high at y 952, so its bottom edge is at 982, the bottom of the screen.
    private static let fullRow = CGRect(x: 0, y: 952, width: 1512, height: 30)

    /// Whether two numbers agree to within a millionth of a point, so a product of an inexact factor passes.
    private static func isClose(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) < 0.000_001
    }

    /// Whether two rectangles agree to within a millionth of a point on each edge.
    private static func isClose(_ rect: CGRect, _ expected: CGRect) -> Bool {
        isClose(rect.minX, expected.minX) && isClose(rect.minY, expected.minY)
            && isClose(rect.width, expected.width) && isClose(rect.height, expected.height)
    }

    /// Whether two sizes agree to within a millionth of a point on each side.
    private static func isClose(_ size: CGSize, _ expected: CGSize) -> Bool {
        isClose(size.width, expected.width) && isClose(size.height, expected.height)
    }

    @Test("at full size the popup sits above the bar, with the strip and the gap between them")
    func aboveTheBarWithTheStrip() {
        // Input: a bar 30 high with chrome 66, so the popup is 96 high; a gap of 8; the strip shown; full size.
        // Expected: the distance from the bar is the gap 8 plus the 22 point strip, which is 30. The top is 952
        // less 30 less 96, which is 826. The frame is 1512 wide, the host is 1512 by 96 and the tile row is 30.
        let layout = EditPopupScale.layout(
            row: EditPopupScaleTests.fullRow, display: EditPopupScaleTests.screen,
            sizes: EditPopupScale.Sizes(barNaturalHeight: 30, chromeHeight: 66, popupGap: 8),
            stripShown: true, scale: .full)
        #expect(layout.frame == CGRect(x: 0, y: 826, width: 1512, height: 96))
        #expect(layout.isBelowBar == false)
        #expect(layout.hostDesignSize == CGSize(width: 1512, height: 96))
        #expect(layout.tileRowDesignHeight == 30)
    }

    @Test("at full size without the strip the popup sits 22 points nearer the bar")
    func aboveTheBarWithoutTheStrip() {
        // Input: the same bar and popup, but with the strip hidden. Expected: the distance is only the 8 point
        // gap, so the top is 952 less 8 less 96, which is 848.
        let layout = EditPopupScale.layout(
            row: EditPopupScaleTests.fullRow, display: EditPopupScaleTests.screen,
            sizes: EditPopupScale.Sizes(barNaturalHeight: 30, chromeHeight: 66, popupGap: 8),
            stripShown: false, scale: .full)
        #expect(layout.frame == CGRect(x: 0, y: 848, width: 1512, height: 96))
        #expect(layout.isBelowBar == false)
    }

    @Test("a popup with no room above the bar goes below it")
    func belowTheBarWithoutRoomAbove() {
        // Input: the bar 20 points from the top of the screen, so a popup above would start at 20 less 30 less
        // 96, which is -106. Expected: the popup goes below the bar, starting at the bar's bottom edge 50 plus the
        // distance 30, which is 80. The layout reports that the popup is below the bar.
        let row = CGRect(x: 0, y: 20, width: 1512, height: 30)
        let layout = EditPopupScale.layout(
            row: row, display: EditPopupScaleTests.screen,
            sizes: EditPopupScale.Sizes(barNaturalHeight: 30, chromeHeight: 66, popupGap: 8),
            stripShown: true, scale: .full)
        #expect(layout.frame == CGRect(x: 0, y: 80, width: 1512, height: 96))
        #expect(layout.isBelowBar == true)
    }

    @Test("at 0.85 the popup is 90 points high, and its gap and strip scale with the factor")
    func popupAtEightyFive() {
        // Input: a bar 40 high (34 on the screen) with chrome 66, so the natural popup is 106 and on the screen 90,
        // since 106 times 0.85 is 90.1. The gap 8 times 0.85 is 6.8, and the strip is 19, since 22 times 0.85 is
        // 18.7. Expected: the top is 948 less 25.8 (6.8 plus 19) less 90, which is 832.2. The host is 1512 wide and
        // 90 over 0.85 tall. The tile row is 34 over 0.85, which is 40.
        let scale = BarScale.choose(displayWidth: 1285.2, testValue: nil, keeping: .full)
        let row = CGRect(x: 0, y: 948, width: 1285.2, height: 34)
        let screen = CGRect(x: 0, y: 0, width: 1285.2, height: 982)
        let layout = EditPopupScale.layout(
            row: row, display: screen,
            sizes: EditPopupScale.Sizes(barNaturalHeight: 40, chromeHeight: 66, popupGap: 8),
            stripShown: true, scale: scale)
        #expect(EditPopupScaleTests.isClose(layout.frame, CGRect(x: 0, y: 832.2, width: 1285.2, height: 90)))
        #expect(EditPopupScaleTests.isClose(layout.hostDesignSize, CGSize(width: 1512, height: 90 / 0.85)))
        #expect(EditPopupScaleTests.isClose(layout.tileRowDesignHeight, 40))
        #expect(layout.isBelowBar == false)
    }

    @Test("at 0.75 the popup is 75 points high, its strip is 17 (the 16.5 tie rounds up)")
    func popupAtSeventyFive() {
        // Input: a bar 40 high (30 on the screen) with chrome 60, so the natural popup is 100 and on the screen
        // 75. The gap 8 times 0.75 is 6, and the strip is 17, since 22 times 0.75 is the 16.5 tie that rounds up.
        // Expected: the top is 952 less 23 (6 plus 17) less 75, which is 854. The host is 1512 by 100, and the
        // tile row is 40.
        let scale = BarScale.choose(displayWidth: 1134, testValue: nil, keeping: .full)
        let row = CGRect(x: 0, y: 952, width: 1134, height: 30)
        let screen = CGRect(x: 0, y: 0, width: 1134, height: 982)
        let layout = EditPopupScale.layout(
            row: row, display: screen,
            sizes: EditPopupScale.Sizes(barNaturalHeight: 40, chromeHeight: 60, popupGap: 8),
            stripShown: true, scale: scale)
        #expect(layout.frame == CGRect(x: 0, y: 854, width: 1134, height: 75))
        #expect(layout.hostDesignSize == CGSize(width: 1512, height: 100))
        #expect(layout.tileRowDesignHeight == 40)
    }
}
