import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The group picker at the bar's scale: whether its names fit the bar, and where it goes and how big it is on the
/// screen. The picker is designed in bar points, and the bar is 1512 design points wide at every scale. Each case
/// states its input and the number the rule gives, so every number can be checked by hand.
@Suite("The group picker's names and frame at the bar's scale")
struct GroupPickerScaleTests {
    /// The display of a 1000 by 800 point screen, whose top edge is at y 0.
    private static let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)

    /// The switch button at x 600, y 300, 40 points wide and 30 high.
    private static let button = CGRect(x: 600, y: 300, width: 40, height: 30)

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

    @Test("the names fit at full size up to the bar's 1512 design points")
    func namesFitAtFullSize() {
        // Input: a display 1512 points wide, which draws the bar at full size, so the bar is 1512 design points
        // wide. Expected: a row 1500 points wide fits, and a row 1520 points wide does not.
        let scale = BarScale.choose(displayWidth: 1512, testValue: nil, keeping: .full)
        #expect(GroupPickerScale.namesFit(designRowWidth: 1500, displayWidth: 1512, scale: scale))
        #expect(!GroupPickerScale.namesFit(designRowWidth: 1520, displayWidth: 1512, scale: scale))
    }

    @Test("the names fit on a 1352 point display, where the bar is still 1512 design points wide")
    func namesFitOnA1352PointDisplay() {
        // Input: a display 1352 points wide, so the factor is 1352 over 1512, about 0.894. Expected: the bar
        // is still 1512 design points wide, so a row 1500 points wide fits and a row 1520 points wide does not.
        let scale = BarScale.choose(displayWidth: 1352, testValue: nil, keeping: .full)
        #expect(GroupPickerScale.namesFit(designRowWidth: 1500, displayWidth: 1352, scale: scale))
        #expect(!GroupPickerScale.namesFit(designRowWidth: 1520, displayWidth: 1352, scale: scale))
    }

    @Test("the names fit at 0.85 with the bar still 1512 design points wide")
    func namesFitAtEightyFive() {
        // Input: a display 1285.2 points wide, which is 0.85 of the design width. Expected: the bar is 1512
        // design points wide, so a row 1500 points wide fits and a row 1520 points wide does not.
        let scale = BarScale.choose(displayWidth: 1285.2, testValue: nil, keeping: .full)
        #expect(GroupPickerScale.namesFit(designRowWidth: 1500, displayWidth: 1285.2, scale: scale))
        #expect(!GroupPickerScale.namesFit(designRowWidth: 1520, displayWidth: 1285.2, scale: scale))
    }

    @Test("the names fit at 0.75 with the bar still 1512 design points wide")
    func namesFitAtSeventyFive() {
        // Input: a display 1134 points wide, which is 0.75 of the design width. Expected: the bar is 1512
        // design points wide, so a row 1500 points wide fits and a row 1520 points wide does not.
        let scale = BarScale.choose(displayWidth: 1134, testValue: nil, keeping: .full)
        #expect(GroupPickerScale.namesFit(designRowWidth: 1500, displayWidth: 1134, scale: scale))
        #expect(!GroupPickerScale.namesFit(designRowWidth: 1520, displayWidth: 1134, scale: scale))
    }

    @Test("at full size the picker keeps its design size and sits 6 points above the button")
    func layoutAtFullSize() {
        // Input: a 200 by 50 picker, a 6 point design gap, the button above, and full size. Expected: the
        // picker's frame beside the button, 200 by 50, at x 440 and y 244; the host at the design size 200 by 50.
        let layout = GroupPickerScale.layout(
            designSize: CGSize(width: 200, height: 50), anchor: GroupPickerScaleTests.button,
            display: GroupPickerScaleTests.screen, designGap: 6, scale: .full)
        #expect(layout.frame == CGRect(x: 440, y: 244, width: 200, height: 50))
        #expect(layout.hostDesignSize == CGSize(width: 200, height: 50))
    }

    @Test("at 0.85 the picker is 170 by 34 points and its 5.1 point gap scales with it")
    func layoutAtEightyFive() {
        // Input: a 200 by 40 picker, a 6 point design gap, and factor 0.85. Expected: the screen size 170 by 34
        // (40 times 0.85 is 34), the gap 5.1, so the top is 300 less 5.1 and 34, which is 260.9, at x 470 (the
        // button's right edge 640 less 170). The host is 200 wide and 34 over 0.85 tall, which is 40.
        let scale = BarScale.choose(displayWidth: 1285.2, testValue: nil, keeping: .full)
        let layout = GroupPickerScale.layout(
            designSize: CGSize(width: 200, height: 40), anchor: GroupPickerScaleTests.button,
            display: GroupPickerScaleTests.screen, designGap: 6, scale: scale)
        #expect(GroupPickerScaleTests.isClose(layout.frame, CGRect(x: 470, y: 260.9, width: 170, height: 34)))
        #expect(GroupPickerScaleTests.isClose(layout.hostDesignSize, CGSize(width: 200, height: 40)))
    }

    @Test("at 0.75 the picker is 150 by 30 points and its 4.5 point gap scales with it")
    func layoutAtSeventyFive() {
        // Input: a 200 by 40 picker, a 6 point design gap, and factor 0.75. Expected: the screen size 150 by 30,
        // the gap 4.5, so the top is 300 less 4.5 and 30, which is 265.5, at x 490 (640 less 150). The host is
        // 200 wide and 30 over 0.75 tall, which is exactly 40.
        let scale = BarScale.choose(displayWidth: 1134, testValue: nil, keeping: .full)
        let layout = GroupPickerScale.layout(
            designSize: CGSize(width: 200, height: 40), anchor: GroupPickerScaleTests.button,
            display: GroupPickerScaleTests.screen, designGap: 6, scale: scale)
        #expect(GroupPickerScaleTests.isClose(layout.frame, CGRect(x: 490, y: 265.5, width: 150, height: 30)))
        #expect(GroupPickerScaleTests.isClose(layout.hostDesignSize, CGSize(width: 200, height: 40)))
    }
}
