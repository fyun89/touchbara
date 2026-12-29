import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The screen length of a design length at the bar's scale. A length, such as a padding or a gap, is the design
/// length times the factor and is not rounded, so 6 points at 0.85 keeps its tenths. A height rounds to whole
/// points instead (`BarScale.realHeight`). Each case states its input and the number the rule gives.
@Suite("The screen length of a design length at the bar's scale")
struct BarScaleLengthTests {
    /// Whether two numbers agree to within a millionth of a point, so a product of an inexact factor passes.
    private static func isClose(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) < 0.000_001
    }

    /// The scale of a display `width` points wide, with no test value and no earlier scale to keep.
    private static func scale(width: CGFloat) -> BarScale {
        BarScale.choose(displayWidth: width, testValue: nil, keeping: .full)
    }

    @Test("at full size a design length is its own screen length")
    func fullSizeIsIdentity() {
        // Input: a 6 point design length at full size. Expected: 6, since the factor is 1 and nothing is
        // drawn smaller.
        #expect(BarScale.full.realLength(design: 6) == 6)
        #expect(BarScale.realLength(design: 6, factor: 1) == 6)
    }

    @Test("a 6 point padding at 0.85 is 5.1 points, not rounded")
    func paddingAtEightyFiveKeepsItsTenths() {
        // Input: a 6 point design padding on a display 1285.2 points wide, which is 0.85 of the design
        // width. Expected: 6 times 0.85, which is 5.1. A length keeps its fraction.
        let scale = BarScaleLengthTests.scale(width: 1285.2)
        #expect(BarScaleLengthTests.isClose(scale.realLength(design: 6), 5.1))
    }

    @Test("a 4 point gap at 0.75 is 3 points, exactly")
    func gapAtSeventyFiveIsExact() {
        // Input: a 4 point design gap on a display 1134 points wide, which is 0.75 of the design width.
        // Expected: 4 times 0.75, which is 3. The factor 0.75 is exact in binary, so the product is too.
        let scale = BarScaleLengthTests.scale(width: 1134)
        #expect(scale.realLength(design: 4) == 3)
    }

    @Test("the instance form and the static form give the same length")
    func instanceAndStaticFormsAgree() {
        // Input: a 22 point design length at 0.85. Expected: 18.7, from the instance form and from the static
        // form with the same factor, so the rule is written once and both forms read it.
        let scale = BarScaleLengthTests.scale(width: 1285.2)
        #expect(scale.realLength(design: 22) == BarScale.realLength(design: 22, factor: scale.factor))
        #expect(BarScaleLengthTests.isClose(scale.realLength(design: 22), 18.7))
    }
}
