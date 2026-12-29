import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The sizes of a tooltip at the factor of the bar it belongs to: its font size, the size of its label and the
/// factor an anchor is drawn at. The base values are the theme's: an 11 point font and a 6 point padding. Each
/// case states its input and the number the rule gives, so every number can be checked by hand.
@Suite("The sizes of a tooltip drawn at the bar's scale")
struct TooltipScaleTests {
    /// Whether two numbers agree to within a millionth of a point, so a product of an inexact factor passes.
    private static func isClose(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) < 0.000_001
    }

    @Test("the tooltip font at full size is its base size")
    func fontAtFullSizeIsBaseSize() {
        // Input: an 11 point base font at factor 1. Expected: 11, so a full size tooltip keeps its font.
        #expect(TooltipScale.fontSize(base: 11, factor: 1) == 11)
    }

    @Test("the tooltip font at 0.85 is 9.35 points")
    func fontAtEightyFive() {
        // Input: an 11 point base font at factor 0.85. Expected: 11 times 0.85, which is 9.35.
        #expect(TooltipScaleTests.isClose(TooltipScale.fontSize(base: 11, factor: 0.85), 9.35))
    }

    @Test("the tooltip font at 0.75 is 8.25 points, exactly")
    func fontAtSeventyFive() {
        // Input: an 11 point base font at factor 0.75. Expected: 8.25, since 11 times 0.75 is exact in binary.
        #expect(TooltipScale.fontSize(base: 11, factor: 0.75) == 8.25)
    }

    @Test("a label at full size is its text plus the 6 point padding on each side")
    func labelAtFullSizeAddsPaddingOnEachSide() {
        // Input: text measured 40 by 14 points, a base padding of 6 and factor 1. Expected: 52 by 26, since
        // 40 plus 6 twice is 52 and 14 plus 6 twice is 26.
        let size = TooltipScale.size(textSize: CGSize(width: 40, height: 14), basePadding: 6, factor: 1)
        #expect(size == CGSize(width: 52, height: 26))
    }

    @Test("a label at 0.75 pads 4.5 points on each side")
    func labelAtSeventyFivePadsScaledPadding() {
        // Input: text 40 by 14 points, a base padding of 6 and factor 0.75. Expected: 49 by 23, since the
        // padding is 6 times 0.75, which is 4.5, and 40 plus 4.5 twice is 49, 14 plus 4.5 twice is 23.
        let size = TooltipScale.size(textSize: CGSize(width: 40, height: 14), basePadding: 6, factor: 0.75)
        #expect(size == CGSize(width: 49, height: 23))
    }

    @Test("a label at 0.85 pads 5.1 points on each side")
    func labelAtEightyFivePadsScaledPadding() {
        // Input: text 40 by 14 points, a base padding of 6 and factor 0.85. Expected: 50.2 by 24.2, since the
        // padding is 6 times 0.85, which is 5.1, and 40 plus 5.1 twice is 50.2, 14 plus 5.1 twice is 24.2.
        let size = TooltipScale.size(textSize: CGSize(width: 40, height: 14), basePadding: 6, factor: 0.85)
        #expect(TooltipScaleTests.isClose(size.width, 50.2) && TooltipScaleTests.isClose(size.height, 24.2))
    }

    @Test("an anchor drawn at its design width is at factor 1")
    func anchorDrawnAtDesignWidthIsFullSize() {
        // Input: an anchor drawn 100 points wide with a design width of 100. Expected: 1, nothing is scaled.
        #expect(TooltipScale.drawnFactor(drawnWidth: 100, designWidth: 100) == 1)
    }

    @Test("an anchor drawn 85 points wide of a 100 point design width is at factor 0.85")
    func anchorDrawnAtEightyFiveIsEightyFive() {
        // Input: an anchor drawn 85 points wide with a design width of 100. Expected: 0.85, the drawn share of
        // the design width.
        #expect(TooltipScale.drawnFactor(drawnWidth: 85, designWidth: 100) == 0.85)
    }

    @Test("an anchor with no design width is at factor 1, since nothing was scaled")
    func anchorWithoutDesignWidthIsFullSize() {
        // Input: an anchor with a design width of 0 and a drawn width of 40. Expected: 1, because a width that
        // is not positive gives no ratio, so the tooltip draws at full size.
        #expect(TooltipScale.drawnFactor(drawnWidth: 40, designWidth: 0) == 1)
    }
}
