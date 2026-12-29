import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("When the bar is hidden")
struct BarHiddenRuleTests {
    /// The built-in panel, the display the bar is drawn on: 1512 by 982 points, with its top-left corner at the origin.
    static let builtIn = ActiveDisplay(
        id: 1, isBuiltIn: true, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), isMirrored: false,
        isMain: true)

    @Test("with no bar display, the bar is hidden even when no full screen window covers anything")
    func noBarDisplayHidesTheBar() {
        // Input: no bar display (the lid is closed, or the built-in display is mirrored) and no full screen cover.
        // Expected: hidden, since there is no display to draw the bar on.
        #expect(BarHiddenRule.isHidden(barDisplay: nil, fullScreenCovered: false))
    }

    @Test("a full screen window covering the bar's display hides the bar")
    func coveredBarDisplayHidesTheBar() {
        // Input: the built-in display is the bar's display, and a full screen window covers it. Expected: hidden.
        #expect(BarHiddenRule.isHidden(barDisplay: BarHiddenRuleTests.builtIn, fullScreenCovered: true))
    }

    @Test("an uncovered bar display shows the bar")
    func uncoveredBarDisplayShowsTheBar() {
        // Input: the built-in display is the bar's display, and no full screen window covers it. Expected: not hidden.
        #expect(!BarHiddenRule.isHidden(barDisplay: BarHiddenRuleTests.builtIn, fullScreenCovered: false))
    }
}
