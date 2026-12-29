import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Touch Bar point scaling")
struct TouchBarScalingTests {
    static let viewSize = CGSize(width: 1000, height: 30)
    static let touchBarSize = CGSize(width: 1085, height: 30)

    @Test("the top-left of the view maps to the top-left of the Touch Bar")
    func topLeftMapsToTopLeft() {
        let point = TouchBarScaling.touchBarPoint(
            for: CGPoint(x: 0, y: 30), viewSize: TouchBarScalingTests.viewSize,
            touchBarSize: TouchBarScalingTests.touchBarSize)
        #expect(point == CGPoint(x: 0, y: 0))
    }

    @Test("the bottom-left of the view maps to the bottom-left of the Touch Bar")
    func bottomLeftMapsToBottomLeft() {
        let point = TouchBarScaling.touchBarPoint(
            for: CGPoint(x: 0, y: 0), viewSize: TouchBarScalingTests.viewSize,
            touchBarSize: TouchBarScalingTests.touchBarSize)
        #expect(point == CGPoint(x: 0, y: 30))
    }

    @Test("the centre of the view maps to the centre of the Touch Bar")
    func centreMapsToCentre() {
        let point = TouchBarScaling.touchBarPoint(
            for: CGPoint(x: 500, y: 15), viewSize: TouchBarScalingTests.viewSize,
            touchBarSize: TouchBarScalingTests.touchBarSize)
        #expect(point == CGPoint(x: 542.5, y: 15))
    }

    @Test("x scales by the width ratio and y by the height ratio")
    func scalesEachAxis() {
        let point = TouchBarScaling.touchBarPoint(
            for: CGPoint(x: 250, y: 27), viewSize: TouchBarScalingTests.viewSize,
            touchBarSize: TouchBarScalingTests.touchBarSize)
        #expect(point == CGPoint(x: 271.25, y: 3))
    }

    @Test("a point outside the view is clamped to the nearest edge before it is scaled")
    func outsidePointIsClamped() {
        let past = TouchBarScaling.touchBarPoint(
            for: CGPoint(x: 1100, y: 45), viewSize: TouchBarScalingTests.viewSize,
            touchBarSize: TouchBarScalingTests.touchBarSize)
        #expect(past == CGPoint(x: 1085, y: 0))
        let before = TouchBarScaling.touchBarPoint(
            for: CGPoint(x: -20, y: -5), viewSize: TouchBarScalingTests.viewSize,
            touchBarSize: TouchBarScalingTests.touchBarSize)
        #expect(before == CGPoint(x: 0, y: 30))
    }

    @Test("a view with no width or no height cannot be mapped")
    func zeroSizeIsRejected() {
        let noWidth = TouchBarScaling.touchBarPoint(
            for: CGPoint(x: 1, y: 1), viewSize: CGSize(width: 0, height: 30),
            touchBarSize: TouchBarScalingTests.touchBarSize)
        let noHeight = TouchBarScaling.touchBarPoint(
            for: CGPoint(x: 1, y: 1), viewSize: CGSize(width: 1000, height: 0),
            touchBarSize: TouchBarScalingTests.touchBarSize)
        #expect(noWidth == nil)
        #expect(noHeight == nil)
    }
}
