import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The group ids of `texts`, in the order given. A text that is not an id fails the test loudly and names it.
private func stripTestIDs(_ texts: [String]) throws -> [GroupID] {
    try texts.map { try #require(GroupID($0), "'\($0)' is not a group id") }
}

/// The group tab strip at the bar's scale: its height, its frame on the screen, and the frames of its tabs in the
/// strip's own design units. Each case states its input and the number the rule gives, so every number can be
/// checked by hand.
@Suite("The group tab strip's frame and tab frames at the bar's scale")
struct GroupTabScaleTests {
    /// A row 1512 points wide at x 100 and y 500 and 30 points high, so its top edge is at 530 and its bottom at 500.
    private static let fullRow = CGRect(x: 100, y: 500, width: 1512, height: 30)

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

    @Test("the strip is 22 points tall at full size")
    func heightAtFullSizeIsTwentyTwo() {
        // Input: the strip at full size. Expected: 22, the strip's natural height, kept as configured.
        #expect(GroupTabScale.stripHeight(scale: .full) == 22)
    }

    @Test("the strip is 19 points tall at 0.85")
    func heightAtEightyFiveIsNineteen() {
        // Input: the strip at factor 0.85. Expected: 22 times 0.85 is 18.7, which rounds to 19.
        let scale = BarScale.choose(displayWidth: 1285.2, testValue: nil, keeping: .full)
        #expect(GroupTabScale.stripHeight(scale: scale) == 19)
    }

    @Test("the strip is 17 points tall at 0.75, where the 16.5 tie rounds away from zero")
    func heightAtSeventyFiveRoundsTheTieUp() {
        // Input: the strip at factor 0.75. Expected: 22 times 0.75 is exactly 16.5, a tie that rounding takes
        // away from zero to 17. The test pins the tie, so a change of rounding shows up here.
        let scale = BarScale.choose(displayWidth: 1134, testValue: nil, keeping: .full)
        #expect(GroupTabScale.stripHeight(scale: scale) == 17)
    }

    @Test("two named tabs at full size sit 2 points apart, 14 points in from the row's left edge")
    func namedTabsAtFullSize() throws {
        // Input: groups "a" and "b", each name 10 points wide, the full row, the strip above the bar. Expected:
        // each named tab is 28 plus 10, which is 38 wide. The second tab starts at 14 + 38 + 2 = 54, so in strip
        // units the tabs are at 0 and 40. The strip is 78 wide and 22 tall, starting at x 114 (100 + 14) and at
        // y 478 (500 less 22). The host is 78 by 22.
        let ids = try stripTestIDs(["a", "b"])
        let strip = GroupTabScale.strip(
            ids: ids, nameWidths: [10, 10], row: GroupTabScaleTests.fullRow, belowBar: false, scale: .full)
        #expect(strip.frame == CGRect(x: 114, y: 478, width: 78, height: 22))
        #expect(strip.hostDesignSize == CGSize(width: 78, height: 22))
        let first = try #require(strip.tabs.first)
        let last = try #require(strip.tabs.last)
        #expect(strip.tabs.count == 2)
        #expect(first.frame == CGRect(x: 0, y: 0, width: 38, height: 22))
        #expect(last.frame == CGRect(x: 40, y: 0, width: 38, height: 22))
        #expect(strip.tabs.map(\.showsName) == [true, true])
    }

    @Test("icon tabs replace named ones when the named strip is wider than half the bar")
    func iconTabsWhenNamesAreTooWide() throws {
        // Input: names 400 points wide, so each named tab is 428 and the named strip is 858 wide, more than half
        // of the 1512 point bar. Expected: the names drop from every tab. Each icon tab is 24 wide, so the tabs
        // sit at 0 and 26 in strip units, the strip is 50 wide (24 + 2 + 24), and it starts at x 114.
        let ids = try stripTestIDs(["a", "b"])
        let strip = GroupTabScale.strip(
            ids: ids, nameWidths: [400, 400], row: GroupTabScaleTests.fullRow, belowBar: false, scale: .full)
        #expect(strip.frame == CGRect(x: 114, y: 478, width: 50, height: 22))
        #expect(strip.hostDesignSize == CGSize(width: 50, height: 22))
        let first = try #require(strip.tabs.first)
        let last = try #require(strip.tabs.last)
        #expect(first.frame == CGRect(x: 0, y: 0, width: 24, height: 22))
        #expect(last.frame == CGRect(x: 26, y: 0, width: 24, height: 22))
        #expect(strip.tabs.map(\.showsName) == [false, false])
    }

    @Test("a strip below the bar starts at the bar's far edge and runs down from it")
    func stripBelowTheBar() throws {
        // Input: the same two named tabs as the first case, with the strip below the bar, because the bar has
        // no room above it. Expected: the strip starts at y 530, the row's maxY, and runs 22 points further
        // down. Its x is still 114.
        let ids = try stripTestIDs(["a", "b"])
        let strip = GroupTabScale.strip(
            ids: ids, nameWidths: [10, 10], row: GroupTabScaleTests.fullRow, belowBar: true, scale: .full)
        #expect(strip.frame == CGRect(x: 114, y: 530, width: 78, height: 22))
    }

    @Test("at 0.85 the strip is 66.3 points wide and 19 tall, and its tabs keep their design units")
    func stripAtEightyFive() throws {
        // Input: the same two named tabs, a row 1285.2 points wide at x 100 and y 500 and 34 points high (the
        // bar's real height), and factor 0.85. Expected: the strip starts at x 100 plus 14 times 0.85, which is
        // 111.9. Its width is 78 times 0.85, which is 66.3, and its height is 19. It sits above the row, so its
        // y is 500 less 19, which is 481. The tabs keep their design units: 38 wide at 0, and 38 wide at 40. The
        // host is 78 wide and 19 over 0.85 tall.
        let scale = BarScale.choose(displayWidth: 1285.2, testValue: nil, keeping: .full)
        let row = CGRect(x: 100, y: 500, width: 1285.2, height: 34)
        let ids = try stripTestIDs(["a", "b"])
        let strip = GroupTabScale.strip(
            ids: ids, nameWidths: [10, 10], row: row, belowBar: false, scale: scale)
        #expect(GroupTabScaleTests.isClose(strip.frame, CGRect(x: 111.9, y: 481, width: 66.3, height: 19)))
        #expect(GroupTabScaleTests.isClose(strip.hostDesignSize, CGSize(width: 78, height: 19 / 0.85)))
        let first = try #require(strip.tabs.first)
        let last = try #require(strip.tabs.last)
        #expect(GroupTabScaleTests.isClose(first.frame, CGRect(x: 0, y: 0, width: 38, height: 19 / 0.85)))
        #expect(GroupTabScaleTests.isClose(last.frame, CGRect(x: 40, y: 0, width: 38, height: 19 / 0.85)))
    }

    @Test("at 0.75 the strip is 58.5 points wide and 17 tall, starting at x 110.5 and y 483")
    func stripAtSeventyFive() throws {
        // Input: the same two named tabs, a row 1134 points wide at x 100 and y 500 and 30 points high, and factor
        // 0.75. Expected: x is 100 plus 14 times 0.75, which is 110.5. The width is 78 times 0.75, which is 58.5.
        // The height is 22 times 0.75, the 16.5 tie that rounds to 17, so y is 500 less 17, which is 483. The
        // host is 78 wide and 17 over 0.75 tall.
        let scale = BarScale.choose(displayWidth: 1134, testValue: nil, keeping: .full)
        let row = CGRect(x: 100, y: 500, width: 1134, height: 30)
        let ids = try stripTestIDs(["a", "b"])
        let strip = GroupTabScale.strip(
            ids: ids, nameWidths: [10, 10], row: row, belowBar: false, scale: scale)
        #expect(GroupTabScaleTests.isClose(strip.frame, CGRect(x: 110.5, y: 483, width: 58.5, height: 17)))
        #expect(GroupTabScaleTests.isClose(strip.hostDesignSize, CGSize(width: 78, height: 17 / 0.75)))
    }

    @Test("a strip with no tabs is zero wide and starts at the row's left edge")
    func emptyStripIsZeroWide() {
        // Input: no ids and no name widths, the full row, the strip above the bar. Expected: no tabs, and a strip
        // 0 points wide at x 100, the row's left edge, since there is no first tab to start at 14. It is 22 tall,
        // at y 478.
        let strip = GroupTabScale.strip(
            ids: [], nameWidths: [], row: GroupTabScaleTests.fullRow, belowBar: false, scale: .full)
        #expect(strip.frame == CGRect(x: 100, y: 478, width: 0, height: 22))
        #expect(strip.hostDesignSize == CGSize(width: 0, height: 22))
        #expect(strip.tabs.isEmpty)
    }
}
