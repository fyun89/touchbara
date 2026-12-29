import CoreGraphics
import Testing

@testable import TouchbaraCore

/// How much the bar is drawn smaller than its design size on a narrow display. The bar is designed
/// for a display 1512 points wide, the built-in panel of a 14 inch MacBook Pro at its default size.
/// The scale is the display's width over that, capped at 1, so a display 1512 points wide or wider
/// draws the bar at full size. A temporary test value caps the scale at 0.75 or 0.85 for a look on a
/// wide display; any other test value is ignored. The cases of that setting are marked TEMP-SCALE and
/// go with it. Every other case uses display widths only. A height is rounded to whole points below full
/// size, and kept as configured at full size, so a 40.5 point bar stays 40.5 at 1512 and wider. The virtual
/// sizes are the design sizes the bar lays out at. Each case states its input and the number the rule
/// gives, so every number can be checked by hand.
@Suite("How much the bar is drawn smaller on a narrow display")
struct BarScaleTests {
    /// Whether two numbers agree to within a millionth of a point, so a division does not fail a case.
    private static func isClose(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) < 0.000_001
    }

    /// The scale of a display `width` points wide, with no test value and no earlier scale to keep.
    private static func scale(width: CGFloat) -> BarScale {
        BarScale.choose(displayWidth: width, testValue: nil, keeping: .full)
    }

    /// The scale of a display 1352 points wide: 1352 over 1512 of the full size.
    private static let scaleAt1352 = scale(width: 1352)

    /// The scale of a display 1285.2 points wide, which is 0.85 of the design width, with no test value.
    private static let scaleOfEightyFive = scale(width: 1285.2)

    /// The scale of a display 1134 points wide, which is 0.75 of the design width, with no test value.
    private static let scaleOfSeventyFive = scale(width: 1134)

    @Test("a display wider than 1512 points draws the bar at full size")
    func widerThanDesignIsFullSize() {
        // Input: a display 1736 points wide, with no test value. Expected: a factor of 1, because
        // 1736 over 1512 is more than 1 and the scale is capped at 1, so nothing is drawn smaller.
        #expect(BarScaleTests.scale(width: 1736).factor == 1)
    }

    @Test("a display exactly 1512 points wide draws the bar at full size")
    func designWidthIsFullSize() {
        // Input: a display 1512 points wide, with no test value. Expected: a factor of 1, since
        // 1512 over 1512 is 1.
        #expect(BarScaleTests.scale(width: 1512).factor == 1)
    }

    @Test("a display 1352 points wide draws the bar at 1352 over 1512")
    func narrowerDisplayIsItsShareOfDesign() {
        // Input: a display 1352 points wide, with no test value. Expected: 1352 over 1512, about
        // 0.894, so the bar is drawn at that share of its design size on this display.
        #expect(BarScaleTests.isClose(BarScaleTests.scaleAt1352.factor, 1352 / 1512))
    }

    @Test("a display 1024 points wide draws a 40 point bar about 27 points tall")
    func smallestDisplayGivesAboutTwentySevenPoints() {
        // Input: a display 1024 points wide, with no test value, and the bar's height 40. Expected: a
        // real height of 27, since 40 times 1024 over 1512 is 27.09, which rounds to 27.
        let scale = BarScaleTests.scale(width: 1024)
        #expect(scale.realHeight(natural: 40) == 27)
    }

    @Test("TEMP-SCALE: the 0.85 test value is the scale on a wide display")
    func testValueEightyFiveAppliesOnWideDisplay() {
        // TEMP-SCALE. Input: a display 1736 points wide and the test value 0.85. Expected: a factor of
        // 0.85, because the width rule gives 1 there and the test value is the lower of the two.
        let scale = BarScale.choose(displayWidth: 1736, testValue: 0.85, keeping: .full)
        #expect(BarScaleTests.isClose(scale.factor, 0.85))
    }

    @Test("TEMP-SCALE: the 0.75 test value is the scale on a wide display")
    func testValueSeventyFiveAppliesOnWideDisplay() {
        // TEMP-SCALE. Input: a display 1736 points wide and the test value 0.75. Expected: a factor of
        // 0.75, the lower of the width rule's 1 and the test value.
        let scale = BarScale.choose(displayWidth: 1736, testValue: 0.75, keeping: .full)
        #expect(BarScaleTests.isClose(scale.factor, 0.75))
    }

    @Test("TEMP-SCALE: a test value read back from defaults as a 32-bit float is matched")
    func floatReadTestValueApplies() {
        // TEMP-SCALE. Input: a display 1736 points wide and the test value 0.85 as `defaults write
        // -float` stores it, which reads back as about 0.8500000238. Expected: a factor of 0.85, since
        // the value is matched to 0.85 within a float's rounding.
        let floatRead = Double(Float(0.85))
        let scale = BarScale.choose(displayWidth: 1736, testValue: floatRead, keeping: .full)
        #expect(BarScaleTests.isClose(scale.factor, 0.85))
    }

    @Test("TEMP-SCALE: a test value other than 0.75 and 0.85 is ignored")
    func otherTestValuesAreIgnored() {
        // TEMP-SCALE. Input: a display 1736 points wide with the test value 0.5, then with 0.8.
        // Expected: a factor of 1 each time, as if no test value were set, because only 0.75 and 0.85
        // are forced.
        let half = BarScale.choose(displayWidth: 1736, testValue: 0.5, keeping: .full)
        let eightyPercent = BarScale.choose(displayWidth: 1736, testValue: 0.8, keeping: .full)
        #expect(half.factor == 1)
        #expect(eightyPercent.factor == 1)
    }

    @Test("TEMP-SCALE: an ignored test value leaves the width rule in charge on a narrow display")
    func ignoredTestValueKeepsWidthRule() {
        // TEMP-SCALE. Input: a display 1147 points wide with the test value 0.5. Expected: 1147 over
        // 1512, about 0.759, the width rule alone, since the test value is ignored.
        let scale = BarScale.choose(displayWidth: 1147, testValue: 0.5, keeping: .full)
        #expect(BarScaleTests.isClose(scale.factor, 1147 / 1512))
    }

    @Test("TEMP-SCALE: a test value only caps the scale, so on a 1147 point display the width applies")
    func testValueOnlyCapsTheScale() {
        // TEMP-SCALE. Input: a display 1147 points wide and the test value 0.85. Expected: 1147 over
        // 1512, about 0.759, because the width rule is lower than the test value and the test value
        // never raises the scale.
        let scale = BarScale.choose(displayWidth: 1147, testValue: 0.85, keeping: .full)
        #expect(BarScaleTests.isClose(scale.factor, 1147 / 1512))
    }

    @Test("with no bar display the scale keeps the last one")
    func noDisplayKeepsTheLastScale() {
        // Input: no display (the lid is closed) after a scale of 0.85, with no test value. Expected:
        // 0.85 again, so the bar keeps its size while there is no display to draw it on.
        let kept = BarScale.choose(
            displayWidth: nil, testValue: nil, keeping: BarScaleTests.scaleOfEightyFive)
        #expect(BarScaleTests.isClose(kept.factor, 0.85))
    }

    @Test("TEMP-SCALE: with no bar display a test value does not apply, so the scale is full size")
    func testValueWithNoDisplayDoesNotApply() {
        // TEMP-SCALE. Input: no display (the lid is closed), the test value 0.75 and the last scale of
        // full size. Expected: full size, since a test value is only a cap on a bar that has a display.
        let scale = BarScale.choose(displayWidth: nil, testValue: 0.75, keeping: .full)
        #expect(scale.factor == 1)
    }

    @Test("a display with no positive width keeps the last scale")
    func zeroOrNegativeWidthKeepsTheLastScale() {
        // Input: a display 0 points wide, then one -10 points wide, each after a scale of 1352 over
        // 1512. Expected: that same scale each time, since a width that is not positive cannot be
        // divided by, and the scale never becomes 0.
        let last = BarScaleTests.scaleAt1352
        let zero = BarScale.choose(displayWidth: 0, testValue: nil, keeping: last)
        let negative = BarScale.choose(displayWidth: -10, testValue: nil, keeping: last)
        #expect(zero == last)
        #expect(negative == last)
    }

    @Test("the real height is the bar's height times the scale, rounded to whole points")
    func realHeightIsWholePoints() {
        // Input: the bar's height 40 at the scales 1, 0.85, 0.75 and 1147 over 1512 (about 0.759).
        // Expected: real heights of 40, 34, 30 and 30 points. 40 times 0.759 is 30.34, which rounds
        // to 30.
        let narrow = BarScaleTests.scale(width: 1147)
        #expect(BarScale.full.realHeight(natural: 40) == 40)
        #expect(BarScaleTests.scaleOfEightyFive.realHeight(natural: 40) == 34)
        #expect(BarScaleTests.scaleOfSeventyFive.realHeight(natural: 40) == 30)
        #expect(narrow.realHeight(natural: 40) == 30)
    }

    @Test("the virtual height is the real height over the scale, so the layout sees the design height")
    func virtualHeightIsRealOverScale() {
        // Input: the bar's height 40 at the scale 0.85 (real 34) and at 0.75 (real 30). Expected: a
        // virtual height of 40 both times, since 34 over 0.85 and 30 over 0.75 are both 40. The layout
        // is built at the design height, and the real height is that height times the scale.
        let eightyFive = BarScaleTests.scaleOfEightyFive.virtualHeight(natural: 40)
        let seventyFive = BarScaleTests.scaleOfSeventyFive.virtualHeight(natural: 40)
        #expect(BarScaleTests.isClose(eightyFive, 40))
        #expect(BarScaleTests.isClose(seventyFive, 40))
    }

    @Test("a virtual height that is not a whole number keeps the scale as the ratio of both axes")
    func virtualHeightFollowsTheRoundedRealHeight() {
        // Input: the bar's height 40 on a display 1147 points wide, whose scale 1147 over 1512 gives a
        // real height of 30. Expected: a virtual height of 30 over that scale, about 39.55, so the real
        // height over the virtual height is the scale again and the bar's x and y scale alike.
        let narrow = BarScaleTests.scale(width: 1147)
        let virtual = narrow.virtualHeight(natural: 40)
        #expect(BarScaleTests.isClose(virtual, 30 / (1147 / 1512)))
        #expect(BarScaleTests.isClose(narrow.realHeight(natural: 40) / virtual, 1147 / 1512))
    }

    @Test("the edit popup takes the same rule with its own natural height")
    func popupHeightFollowsTheRule() {
        // Input: the popup's natural height 106, which is the bar's 40 points plus 66 points of rows,
        // at the scale 0.85. Expected: a real height of 90, since 106 times 0.85 is 90.1, and a virtual
        // height of 90 over 0.85, about 105.88.
        let scale = BarScaleTests.scaleOfEightyFive
        #expect(scale.realHeight(natural: 106) == 90)
        #expect(BarScaleTests.isClose(scale.virtualHeight(natural: 106), 90 / 0.85))
    }

    @Test("the virtual width is the real width over the scale")
    func virtualWidthIsRealOverScale() {
        // Input: a real width of 1352 at the scale 1352 over 1512, and a real width of 1147 at the
        // scale 1147 over 1512. Expected: a virtual width of 1512 both times, the design width.
        let at1352 = BarScaleTests.scaleAt1352
        let at1147 = BarScaleTests.scale(width: 1147)
        #expect(BarScaleTests.isClose(at1352.virtualWidth(real: 1352), 1512))
        #expect(BarScaleTests.isClose(at1147.virtualWidth(real: 1147), 1512))
    }

    @Test("at full size the sizes do not change")
    func fullSizeChangesNothing() {
        // Input: the full scale, the bar's height 40 and a real width of 1736. Expected: a real height
        // of 40, a virtual height of 40 and a virtual width of 1736, so nothing is drawn smaller or
        // larger than the design.
        let full = BarScale.full
        #expect(full.realHeight(natural: 40) == 40)
        #expect(BarScaleTests.isClose(full.virtualHeight(natural: 40), 40))
        #expect(BarScaleTests.isClose(full.virtualWidth(real: 1736), 1736))
        // Input: the full scale and a fractional height of 40.5, which the config reader keeps.
        // Expected: a real height and a virtual height of 40.5, not 41, because a fractional height
        // must not change at 1512 and wider.
        #expect(full.realHeight(natural: 40.5) == 40.5)
        #expect(BarScaleTests.isClose(full.virtualHeight(natural: 40.5), 40.5))
    }
}
