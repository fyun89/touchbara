import CoreGraphics
import Testing

@testable import TouchbaraCore

/// When a press on the resize grip of a bar item becomes a resize. The press must move the threshold from
/// where it began before it resizes anything, so a press that does not move, or moves less, is a press and
/// nothing more. The reach is a straight line, the same reach that starts a drag of an item, and it counts
/// in every direction. These tests pin the threshold itself, the directions it counts in, and a pointer
/// value that is not a number.
@Suite("When a press on the resize grip becomes a resize")
struct ResizeGripPressTests {
    /// The threshold of the grip in points, as the app gives it (`BarTheme.editDragThreshold`).
    static let threshold: CGFloat = 4
    /// Where the press began, in window coordinates.
    static let start = CGPoint(x: 300, y: 12)

    /// One pointer position, the answer for it, and a short name for the test output.
    struct ReachCase: CustomStringConvertible, Sendable {
        /// Where the pointer is now, in window coordinates.
        let point: CGPoint
        /// Whether the press has covered the threshold and so begins a resize.
        let starts: Bool
        /// A short name for the case.
        let name: String

        var description: String {
            name
        }
    }

    /// Pointer positions around the threshold, each measured from `ResizeGripPressTests.start`.
    static let reaches: [ReachCase] = [
        ReachCase(point: CGPoint(x: 300, y: 12), starts: false, name: "no movement"),
        ReachCase(point: CGPoint(x: 303, y: 12), starts: false, name: "three points right"),
        ReachCase(point: CGPoint(x: 304, y: 12), starts: true, name: "four points right"),
        ReachCase(point: CGPoint(x: 296, y: 12), starts: true, name: "four points left"),
        ReachCase(point: CGPoint(x: 300, y: 8), starts: true, name: "four points down"),
        ReachCase(point: CGPoint(x: 302, y: 14), starts: false, name: "two right and two up"),
        ReachCase(point: CGPoint(x: 303, y: 15), starts: true, name: "three right and three up")
    ]

    @Test(
        "a press begins a resize once the pointer has moved the threshold in a straight line, and not before",
        arguments: ResizeGripPressTests.reaches)
    func beginsOnlyAtTheThreshold(_ reach: ReachCase) {
        // Input: a press at (300, 12) and the pointer at each position in `reaches`, with the threshold of 4 points.
        // Expected: a resize begins for four points right, four left, four down, and for three right and three up,
        // which is 4.24 points in a straight line. It does not begin for no movement, three points right, or two
        // right and two up, which is 2.83 points. Why: the threshold is the reach of a press, measured in a straight
        // line and inclusive at its edge, so a press that wobbles a little still does nothing and a deliberate
        // movement resizes at once. Two right and two up sums to 4 along the axes, so the test also rules out a
        // reach that adds the two parts.
        let answer = ResizeGripPress.startsResize(
            from: ResizeGripPressTests.start, to: reach.point, threshold: ResizeGripPressTests.threshold)
        #expect(answer == reach.starts, "\(reach.name)")
    }

    @Test("a pointer position that is not a number does not begin a resize")
    func aPointerThatIsNotANumberDoesNotBegin() {
        // Input: a press at (300, 12) and a pointer whose x is not a number, with the threshold of 4 points.
        // Expected: no resize begins. Why: a stray value from the pointer must not start a resize the user did not
        // make, and a comparison with a value that is not a number is false, so the press stays a press.
        let stray = CGPoint(x: CGFloat.nan, y: 12)
        let answer = ResizeGripPress.startsResize(
            from: ResizeGripPressTests.start, to: stray, threshold: ResizeGripPressTests.threshold)
        #expect(answer == false)
    }
}
