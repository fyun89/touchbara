import CoreGraphics
import Testing

@testable import TouchbaraSystem

/// The points of a half point lattice over `rect`, from its bottom left corner up to, but not including, its top right
/// one. `CGRect.contains(_:)` leaves out the right and top edges, so these are the points the rect holds.
private func latticePoints(over rect: CGRect) -> [CGPoint] {
    var points = [CGPoint]()
    for across in stride(from: rect.minX, to: rect.maxX, by: 0.5) {
        for height in stride(from: rect.minY, to: rect.maxY, by: 0.5) {
            points.append(CGPoint(x: across, y: height))
        }
    }
    return points
}

/// The drawn grip wins over the press slop of the remove mark, and only the mark's own box removes an item where
/// the grip lies under it. Bounds use the unflipped coordinates of an AppKit view, so y grows up and the mark
/// sits in the top right corner. The 40 pt bar is the default height and the 30 pt bar the shortest, where the
/// grip and the mark overlap most.
@Suite("A press on the drawn grip resizes the item, and only the mark's own box removes it")
struct EditMarkStripPressTests {
    /// One bar height, with the bounds of an item on a bar of that height, which is as tall as the bar less 8 pt.
    struct BarHeightCase: CustomStringConvertible, Sendable {
        /// The name of the bar height, so a failing expectation names it.
        let label: String
        /// The bounds of the item, in unflipped AppKit coordinates.
        let bounds: CGRect

        var description: String {
            label
        }
    }

    private static let itemStyle = EditMarkStyle(size: 14, inset: 3, hitSlop: 3)
    private static let spacerStyle = EditMarkStyle(size: 8, inset: 2, hitSlop: 0)
    /// A 40 pt bar: its item is 100 by 32. Its mark covers x 83 to 97 and y 15 to 29, and its grip covers x 96 to 98
    /// and y 1 to 15, so the two only touch.
    private static let fortyPointBar = CGRect(x: 0, y: 0, width: 100, height: 32)
    /// A 30 pt bar: its item is 100 by 22. Its mark covers x 83 to 97 and y 5 to 19, and its grip covers x 96 to 98
    /// and y -1.5 to 12.5, so the two overlap at x 96 to 97 and y 5 to 12.5.
    private static let thirtyPointBar = CGRect(x: 0, y: 0, width: 100, height: 22)
    /// A 16 by 32 spacer in a 40 pt bar. Its mark covers x 6 to 14 and y 22 to 30 and has no slop.
    private static let spacerBounds = CGRect(x: 0, y: 0, width: 16, height: 32)
    static let bars: [BarHeightCase] = [
        BarHeightCase(label: "a 40 pt bar", bounds: Self.fortyPointBar),
        BarHeightCase(label: "a 30 pt bar", bounds: Self.thirtyPointBar)
    ]

    @Test("a press on the top of the grip at a 40 pt bar resizes the item and does not remove it")
    func aPressOnTheTopOfTheGripResizesAt40Points() {
        // Input: a press at (97.5, 13) on a 40 pt item. It lies on the drawn grip (x 96 to 98, y 1 to 15) and in the
        // slop of the mark (x 80 to 100, y 12 to 32), but outside the mark's own box (x 83 to 97, y 15 to 29).
        // Expected: the press resizes the item and does not remove it. Why: the drawn grip wins over the slop of the
        // mark, so a press on the grip never removes the item.
        let point = CGPoint(x: 97.5, y: 13)
        let style = Self.itemStyle
        #expect(!EditMarkGeometry.removes(at: point, in: Self.fortyPointBar, style: style))
        #expect(EditMarkGeometry.grips(at: point, in: Self.fortyPointBar, isSpacer: false, style: style))
    }

    @Test("a press on the grip at a 30 pt bar resizes the item and does not remove it")
    func aPressOnTheGripAt30PointsResizes() {
        // Input: a press at (97.5, 9) on a 30 pt item. It lies on the drawn grip (x 96 to 98, y -1.5 to 12.5) and in
        // the slop of the mark (x 80 to 100, y 2 to 22), but outside the mark's own box (x 83 to 97, y 5 to 19).
        // Expected: the press resizes the item and does not remove it. Why: at the shortest bar the slop of the mark
        // reaches under the grip, and the drawn grip wins over that slop.
        let point = CGPoint(x: 97.5, y: 9)
        let style = Self.itemStyle
        #expect(!EditMarkGeometry.removes(at: point, in: Self.thirtyPointBar, style: style))
        #expect(EditMarkGeometry.grips(at: point, in: Self.thirtyPointBar, isSpacer: false, style: style))
    }

    @Test("presses on the grip of a 60 pt item resize it, except where they lie in the mark's box")
    func theReviewProbesResizeOutsideTheMarksBox() {
        // Input: a 60 by 32 item (on a 40 pt bar) and a 60 by 22 item (on a 30 pt bar), with the item style. The
        // presses at x 57 lie on the drawn grip (x 56 to 58): at y 13, 14.9, 6 and 11.9 on the 40 pt item, and at y
        // 5.5 and 1 on the 30 pt item. Expected: each resizes the item and does not remove it. The press at (56.5, 5.5)
        // on the 30 pt item lies in the mark's box (x 43 to 57, y 5 to 19) and removes it. Why: the slop of the
        // mark used to take the presses at y 13, 14.9 and 5.5 and remove the item, and the drawn grip now wins
        // over that slop.
        let style = Self.itemStyle
        let wide = CGRect(x: 0, y: 0, width: 60, height: 32)
        let short = CGRect(x: 0, y: 0, width: 60, height: 22)
        let resizing: [(CGRect, CGPoint)] = [
            (wide, CGPoint(x: 57, y: 13)),
            (wide, CGPoint(x: 57, y: 14.9)),
            (wide, CGPoint(x: 57, y: 6)),
            (wide, CGPoint(x: 57, y: 11.9)),
            (short, CGPoint(x: 57, y: 5.5)),
            (short, CGPoint(x: 57, y: 1))
        ]
        for (bounds, point) in resizing {
            #expect(!EditMarkGeometry.removes(at: point, in: bounds, style: style), "\(point)")
            #expect(EditMarkGeometry.grips(at: point, in: bounds, isSpacer: false, style: style), "\(point)")
        }
        let inTheMarkBox = CGPoint(x: 56.5, y: 5.5)
        #expect(EditMarkGeometry.removes(at: inTheMarkBox, in: short, style: style))
        #expect(!EditMarkGeometry.grips(at: inTheMarkBox, in: short, isSpacer: false, style: style))
    }

    @Test(
        "the centre of the mark removes the item and never resizes it, at a 40 pt bar and at a 30 pt bar",
        arguments: EditMarkStripPressTests.bars)
    func theCentreOfTheMarkStillRemoves(_ bar: BarHeightCase) {
        // Input: the centre of the mark of a 100 pt item on the bar given. Expected: the press removes the item
        // and does not resize it. Why: the drawn X still removes, and the grip never takes a press from the mark.
        // This passed before the fix too, so it guards the mark's job.
        let style = Self.itemStyle
        let mark = EditMarkGeometry.markRect(in: bar.bounds, style: style)
        let centre = CGPoint(x: mark.midX, y: mark.midY)
        #expect(EditMarkGeometry.removes(at: centre, in: bar.bounds, style: style), "\(bar.label)")
        #expect(
            !EditMarkGeometry.grips(at: centre, in: bar.bounds, isSpacer: false, style: style), "\(bar.label)"
        )
    }

    @Test("a press in the mark's slop outside the grip still removes the item")
    func theSlopOutsideTheGripStillRemoves() {
        // Input: four presses in the slop of the mark but outside the grip: (85, 13) on a 40 pt item and (85, 4) on
        // a 30 pt item, both just below the mark, and (99.5, 20) on a 40 pt item and (99.5, 12) on a 30 pt item, both
        // right of the grip. Expected: each press removes the item. Why: the drawn grip wins over the slop only where
        // it lies, so the rest of the slop keeps its 3 pt of reach.
        let style = Self.itemStyle
        let presses: [(CGRect, CGPoint)] = [
            (Self.fortyPointBar, CGPoint(x: 85, y: 13)),
            (Self.thirtyPointBar, CGPoint(x: 85, y: 4)),
            (Self.fortyPointBar, CGPoint(x: 99.5, y: 20)),
            (Self.thirtyPointBar, CGPoint(x: 99.5, y: 12))
        ]
        for (bounds, point) in presses {
            #expect(EditMarkGeometry.removes(at: point, in: bounds, style: style), "\(point)")
        }
    }

    @Test("where the mark's own box lies over the grip at a 30 pt bar, the press removes the item")
    func theMarkBoxWinsOverTheGripWhereTheyOverlap() {
        // Input: a press at (96.5, 8) on a 30 pt item, inside the mark's box (x 83 to 97, y 5 to 19) and on the drawn
        // grip (x 96 to 98, y -1.5 to 12.5). Expected: the press removes the item and does not resize it. Why: the
        // drawn X still removes, so the grip never takes a press from the mark it lies under.
        let point = CGPoint(x: 96.5, y: 8)
        let style = Self.itemStyle
        #expect(EditMarkGeometry.removes(at: point, in: Self.thirtyPointBar, style: style))
        #expect(!EditMarkGeometry.grips(at: point, in: Self.thirtyPointBar, isSpacer: false, style: style))
    }

    @Test(
        "no press on the grip outside the mark's box removes the item, and every one resizes it",
        arguments: EditMarkStripPressTests.bars)
    func noPressOnTheGripOutsideTheMarkRemoves(_ bar: BarHeightCase) {
        // Input: every point of a half point lattice over the part of the drawn grip that lies in the bounds, on a
        // 40 pt bar and on a 30 pt bar, leaving out the points in the mark's box. Expected: no point removes the item
        // and every point resizes it. Why: the drawn grip wins over the slop of the mark, so a press on the grip
        // outside the X's own box never removes the item, and each such press resizes it.
        let style = Self.itemStyle
        let mark = EditMarkGeometry.markRect(in: bar.bounds, style: style)
        let grip = EditMarkGeometry.gripRect(in: bar.bounds, isSpacer: false).intersection(bar.bounds)
        let points = latticePoints(over: grip).filter { !mark.contains($0) }
        let removing = points.filter { EditMarkGeometry.removes(at: $0, in: bar.bounds, style: style) }
        let notResizing = points.filter {
            !EditMarkGeometry.grips(at: $0, in: bar.bounds, isSpacer: false, style: style)
        }
        #expect(!points.isEmpty, "\(bar.label) has presses to test")
        #expect(removing.isEmpty, "\(bar.label): \(removing.count) presses on the grip remove the item")
        #expect(
            notResizing.isEmpty, "\(bar.label): \(notResizing.count) presses on the grip do not resize it")
    }

    @Test("a spacer's drawn grip never removes the spacer, and every press on it resizes the spacer")
    func aSpacerGripNeverRemovesIt() {
        // Input: every point of a half point lattice over the drawn grip of a 16 by 32 spacer in a 40 pt bar, whose
        // mark covers x 6 to 14 and y 22 to 30 and has no slop. Expected: no point removes the spacer and every point
        // resizes it. Why: a spacer's mark has no slop, so nothing outside the mark removes the spacer, and its handle
        // covers the grip.
        let style = Self.spacerStyle
        let bounds = Self.spacerBounds
        let grip = EditMarkGeometry.gripRect(in: bounds, isSpacer: true).intersection(bounds)
        let points = latticePoints(over: grip)
        let removing = points.filter { EditMarkGeometry.removes(at: $0, in: bounds, style: style) }
        let notResizing = points.filter {
            !EditMarkGeometry.grips(at: $0, in: bounds, isSpacer: true, style: style)
        }
        #expect(!points.isEmpty, "the spacer grip has presses to test")
        #expect(removing.isEmpty, "\(removing.count) presses on a spacer's grip remove it")
        #expect(notResizing.isEmpty, "\(notResizing.count) presses on a spacer's grip do not resize it")
    }
}
