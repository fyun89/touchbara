import CoreGraphics
import Testing

@testable import TouchbaraCore

/// How far a resize drag has moved sideways from where its press began. The app takes the press and the pointer in the
/// bar's layer, whose points are the drawn-bar points the layout works in, so the movement feeds `ResizeDrag` in the
/// grid's own points: one grid unit is 22 of them. These tests pin the sign and the origin of the movement, a move that
/// is only up or down, and a pointer value that is not a number.
@Suite("How far a resize drag has moved sideways from its press")
struct ResizeGripHorizontalMovementTests {
    /// Where the press began, in the layer's points.
    static let start = CGPoint(x: 300, y: 12)

    @Test("a pointer to the right of the press moves a positive distance, and to the left a negative one")
    func movesPositiveToTheRightAndNegativeToTheLeft() {
        // Input: a press at (300, 12), then the pointer at (322, 12) and at (290, 12).
        // Expected: +22 for the pointer to the right and -10 to the left, each measured from the press. Why: a
        // resize grows an item as the pointer moves right, so the sign follows the pointer's own direction, and the
        // origin is the press itself, since the overlay moves while the item is resized.
        let right = ResizeGripPress.horizontalMovement(from: Self.start, to: CGPoint(x: 322, y: 12))
        let left = ResizeGripPress.horizontalMovement(from: Self.start, to: CGPoint(x: 290, y: 12))
        #expect(right == 22)
        #expect(left == -10)
    }

    @Test("a move only up or down moves the item sideways by nothing")
    func aVerticalMoveIsNoSidewaysMovement() {
        // Input: a press at (300, 12), then the pointer straight up at (300, 40).
        // Expected: 0. Why: the grip resizes by the pointer's side to side movement alone, so a pointer that rises or
        // falls with no sideways part changes no width.
        let upward = ResizeGripPress.horizontalMovement(from: Self.start, to: CGPoint(x: 300, y: 40))
        #expect(upward == 0)
    }

    @Test("a pointer position that is not a number is a movement that a drag does not count")
    func aPointerThatIsNotANumberIsNotCounted() {
        // Input: a press at (300, 12), then the pointer at x = NaN, for an item of 3 units.
        // Expected: the movement is NaN, and `ResizeDrag.step` answers 3 units, the units the item holds. Why: a stray
        // pointer value must not resize the item, and `ResizeDrag` is where a NaN movement is counted as none.
        let moved = ResizeGripPress.horizontalMovement(from: Self.start, to: CGPoint(x: CGFloat.nan, y: 12))
        #expect(moved.isNaN)
        let step = ResizeDrag.step(startUnits: 3, dx: moved, range: 2...10, maxUnits: 20)
        #expect(step.units == 3)
    }

    @Test("a sideways movement of 22 points moves the item one grid unit, and the same back the other way")
    func twentyTwoPointsMoveOneUnit() {
        // Input: a press at (300, 12), then the pointer 22 points to the right and 22 points to the left, for an item
        // of 3 units with room for 20.
        // Expected: 4 units to the right and 2 units to the left. Why: one grid unit is 22 points, so a drag of one
        // unit moves the item one unit and its new edge lands on a grid slat.
        let right = ResizeGripPress.horizontalMovement(from: Self.start, to: CGPoint(x: 322, y: 12))
        let left = ResizeGripPress.horizontalMovement(from: Self.start, to: CGPoint(x: 278, y: 12))
        #expect(ResizeDrag.step(startUnits: 3, dx: right, range: 2...10, maxUnits: 20).units == 4)
        #expect(ResizeDrag.step(startUnits: 3, dx: left, range: 2...10, maxUnits: 20).units == 2)
    }
}
