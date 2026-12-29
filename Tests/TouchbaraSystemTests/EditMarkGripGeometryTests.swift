import CoreGraphics
import Testing

@testable import TouchbaraSystem

/// Every point of a half point lattice over `bounds`, from its bottom left corner to its top right one, so
/// that a sweep of an overlay covers all of it.
///
/// - Parameter bounds: the bounds the overlay fills, in unflipped AppKit coordinates.
private func latticePoints(in bounds: CGRect) -> [CGPoint] {
    var points = [CGPoint]()
    for x in stride(from: 0, through: bounds.maxX, by: 0.5) {
        for y in stride(from: 0, through: bounds.maxY, by: 0.5) {
            points.append(CGPoint(x: x, y: y))
        }
    }
    return points
}

/// The resize grip on the right edge of an item and of a spacer, and which presses resize it. Bounds use the
/// unflipped coordinates of an AppKit view, so y grows up and the remove mark sits at the top right: the grip
/// is low on the right edge, clear of that mark, and a press on the mark removes instead of resizing.
@Suite("Where the resize grip sits and which presses resize an item")
struct EditMarkGripGeometryTests {
    private static let itemStyle = EditMarkStyle(size: 14, inset: 3, hitSlop: 3)
    private static let spacerStyle = EditMarkStyle(size: 8, inset: 2, hitSlop: 0)
    private static let itemBounds = CGRect(x: 0, y: 0, width: 100, height: 32)
    private static let narrowBounds = CGRect(x: 0, y: 0, width: 38, height: 32)
    private static let spacerBounds = CGRect(x: 0, y: 0, width: 16, height: 30)

    @Test("the grip of an item is a 2 by 14 strip low on its right edge, clear of the mark")
    func itemGripSitsLowOnTheRightEdge() {
        // Input: a 100 by 32 item and a 38 by 32 item. Expected: the rects (96, 1, 2, 14) and (34, 1, 2, 14),
        // a 2 pt wide and 14 pt tall strip whose right edge is 2 pt inside the right edge of the bounds and
        // whose middle is a quarter of the height up, 8 pt in a 32 pt tall bounds. Why: the mark sits in the
        // top right corner, so a grip centred on the lower half never touches it, and the strip stays inside
        // the bounds.
        let wide = EditMarkGeometry.gripRect(in: Self.itemBounds, isSpacer: false)
        let narrow = EditMarkGeometry.gripRect(in: Self.narrowBounds, isSpacer: false)
        #expect(wide == CGRect(x: 96, y: 1, width: 2, height: 14))
        #expect(narrow == CGRect(x: 34, y: 1, width: 2, height: 14))
    }

    @Test("the grip of a spacer is the same 2 by 14 strip an item draws, low on its right edge")
    func spacerGripIsTheSameStripAsAnItemsGrip() {
        // Input: a 16 by 30 spacer. Expected: the rect (12, 0.5, 2, 14), the same 2 pt wide and 14 pt tall strip an
        // item draws, its middle a quarter of the height up. Why: every resizable overlay shows the same grip low on
        // its right edge and clear of its mark. The hit area of a spacer is wider and is tested apart.
        let grip = EditMarkGeometry.gripRect(in: Self.spacerBounds, isSpacer: true)
        #expect(grip == CGRect(x: 12, y: 0.5, width: 2, height: 14))
    }

    @Test(
        "a press inside the 8 pt strip at the right edge of an item resizes it and one left of it does not")
    func itemHitAreaIsAnEightPointStrip() {
        // Input: presses low in a 100 by 32 item, at the centre of the grip, 7 pt and 12 pt in from the right
        // edge. Expected: the first two resize the item and the third does not. Why: the hit area is 8 pt wide at
        // the right edge, so a press 7 pt in is inside it while a press 12 pt in is past it, and a press further
        // left belongs to the item itself, which a drag moves instead of resizing it.
        let bounds = Self.itemBounds
        let grip = EditMarkGeometry.gripRect(in: bounds, isSpacer: false)
        let centre = CGPoint(x: grip.midX, y: grip.midY)
        let near = CGPoint(x: bounds.maxX - 7, y: grip.midY)
        let far = CGPoint(x: bounds.maxX - 12, y: grip.midY)
        #expect(EditMarkGeometry.grips(at: centre, in: bounds, isSpacer: false, style: Self.itemStyle))
        #expect(EditMarkGeometry.grips(at: near, in: bounds, isSpacer: false, style: Self.itemStyle))
        #expect(!EditMarkGeometry.grips(at: far, in: bounds, isSpacer: false, style: Self.itemStyle))
    }

    @Test("the slop of the item style takes a press 3 pt left of the strip and not one further in")
    func itemHitAreaCarriesTheSlopOfItsStyle() {
        // Input: presses low in a 100 by 32 item, 11 pt and 12 pt in from the right edge, with the item style of
        // 3 pt of slop. Expected: the press 11 pt in resizes the item and the one 12 pt in does not. Why: the 8 pt
        // strip plus 3 pt of slop reaches 11 pt in, so 11 pt in, which is exactly the slop edge, still resizes
        // while 12 pt in is 1 pt outside it. A press may miss the grip as it may miss the mark.
        let bounds = Self.itemBounds
        let near = CGPoint(x: bounds.maxX - 11, y: 8)
        let far = CGPoint(x: bounds.maxX - 12, y: 8)
        #expect(EditMarkGeometry.grips(at: near, in: bounds, isSpacer: false, style: Self.itemStyle))
        #expect(!EditMarkGeometry.grips(at: far, in: bounds, isSpacer: false, style: Self.itemStyle))
    }

    @Test(
        "a press high on the right edge of an item does not resize, since it is far above the grip")
    func itemHitAreaStopsBelowTheMark() {
        // Input: presses 5 pt in from the right edge of a 100 by 32 item, at 8 pt and at 24 pt up, both inside the x
        // range of the strip, and one 5 pt in from the right edge of a 100 by 100 item at 50 pt up. Expected: the
        // press at 8 pt resizes and the other two do not. Why: the grip is 14 pt tall and centred a quarter of the
        // height up, so with 3 pt of slop it reaches 18 pt up in a 32 pt item and 35 pt up in a 100 pt one, and the
        // press at 24 pt is above the mark, which removes the item there, while the press at 50 pt is between the
        // band and that mark, so the vertical range alone refuses it.
        let bounds = Self.itemBounds
        let low = CGPoint(x: bounds.maxX - 5, y: 8)
        let high = CGPoint(x: bounds.maxX - 5, y: 24)
        #expect(EditMarkGeometry.grips(at: low, in: bounds, isSpacer: false, style: Self.itemStyle))
        #expect(!EditMarkGeometry.grips(at: high, in: bounds, isSpacer: false, style: Self.itemStyle))
        let tall = CGRect(x: 0, y: 0, width: 100, height: 100)
        let between = CGPoint(x: tall.maxX - 5, y: 50)
        #expect(!EditMarkGeometry.grips(at: between, in: tall, isSpacer: false, style: Self.itemStyle))
    }

    /// An overlay: what it is, the bounds it fills, whether it is a spacer, and the style the app gives it.
    struct OverlayCase: Sendable {
        /// What the overlay is, so a failing expectation names it.
        let label: String
        /// The bounds the overlay fills, in unflipped AppKit coordinates.
        let bounds: CGRect
        /// Whether the overlay is a spacer, which has its own grip shape.
        let isSpacer: Bool
        /// The style the app gives this kind of overlay.
        let style: EditMarkStyle
    }

    /// A 38 pt item, a 100 pt item and a 16 pt spacer, which is what the kinds of item on the bar can be
    /// resized to.
    static let overlays: [OverlayCase] = [
        OverlayCase(label: "a 38 pt item", bounds: Self.narrowBounds, isSpacer: false, style: Self.itemStyle),
        OverlayCase(label: "a 100 pt item", bounds: Self.itemBounds, isSpacer: false, style: Self.itemStyle),
        OverlayCase(
            label: "a 16 pt spacer", bounds: Self.spacerBounds, isSpacer: true, style: Self.spacerStyle)
    ]

    @Test(
        "no press both resizes an overlay and removes it, and every overlay has presses that resize it",
        arguments: EditMarkGripGeometryTests.overlays)
    func theGripAndTheMarkNeverClaimTheSamePress(_ item: OverlayCase) {
        // Input: every point of a half point lattice over the bounds of a 38 pt item, a 100 pt item and a 16 pt
        // spacer. Expected: no press where a press both resizes and removes, and at least one press that resizes
        // on each of them. Why: the hit area of the grip reaches up into the slop area of the mark, so the rule
        // that the mark wins is the only thing that keeps one press from doing two jobs at once, and the second
        // expectation shows the sweep is not vacuous.
        let bounds = item.bounds
        let style = item.style

        func resizes(_ point: CGPoint) -> Bool {
            EditMarkGeometry.grips(at: point, in: bounds, isSpacer: item.isSpacer, style: style)
        }
        func removes(_ point: CGPoint) -> Bool {
            EditMarkGeometry.removes(at: point, in: bounds, style: style)
        }

        let points = latticePoints(in: bounds)
        let both = points.filter { resizes($0) && removes($0) }
        let someResize = points.contains { resizes($0) }
        #expect(both.isEmpty, "\(item.label): \(both.count) presses both resize and remove")
        #expect(someResize, "\(item.label) has no press that resizes")
    }

    @Test(
        "a press at the centre of the mark removes an item and never resizes it",
        arguments: EditMarkGripGeometryTests.overlays)
    func theCentreOfTheMarkRemovesAndNeverResizes(_ item: OverlayCase) {
        // Input: a press at the centre of the mark of a 38 pt item, of a 100 pt item and of a 16 pt spacer.
        // Expected: the press removes and does not resize. Why: the mark sits at the top right and the grip is low
        // on the right edge, so no press on the mark can also be a press on the grip, which is what keeps the two
        // jobs of the overlay apart.
        let bounds = item.bounds
        let mark = EditMarkGeometry.markRect(in: bounds, style: item.style)
        let centre = CGPoint(x: mark.midX, y: mark.midY)
        #expect(EditMarkGeometry.removes(at: centre, in: bounds, style: item.style), "\(item.label)")
        #expect(!EditMarkGeometry.grips(at: centre, in: bounds, isSpacer: item.isSpacer, style: item.style))
    }

    @Test("a press low on the right 4 pt edge of a spacer resizes it and a press 6 pt in does not")
    func spacerHitAreaIsItsRightEdgeWithNoSlop() {
        // Input: presses in a 16 by 30 spacer, 2 pt, 4.5 pt and 6 pt in from the right edge at 8 pt up, and one 1 pt
        // in at 20 pt up. Expected: only the press 2 pt in resizes. Why: a spacer's handle is its whole right 4 pt
        // edge below its mark, and its style has no slop at all, so the handle stops exactly at the right 4 pt and
        // reaches up to the bottom of the mark at 20 pt. A press past the handle, or level with the bottom of the
        // mark, is not a press on the mark either, the 8 pt square in its top right corner with no slop, so those
        // presses move the spacer.
        let bounds = Self.spacerBounds
        let near = CGPoint(x: bounds.maxX - 2, y: 8)
        let past = CGPoint(x: bounds.maxX - 4.5, y: 8)
        let far = CGPoint(x: bounds.maxX - 6, y: 8)
        let high = CGPoint(x: bounds.maxX - 1, y: 20)
        #expect(EditMarkGeometry.grips(at: near, in: bounds, isSpacer: true, style: Self.spacerStyle))
        #expect(!EditMarkGeometry.grips(at: past, in: bounds, isSpacer: true, style: Self.spacerStyle))
        #expect(!EditMarkGeometry.grips(at: far, in: bounds, isSpacer: true, style: Self.spacerStyle))
        #expect(!EditMarkGeometry.grips(at: high, in: bounds, isSpacer: true, style: Self.spacerStyle))
    }

    @Test("the handle of a spacer runs up to the bottom of its mark and no higher")
    func spacerHandleReachesUpToTheBottomOfItsMark() {
        // Input: presses 1 pt in from the right edge of a 16 by 30 spacer, one 19.5 pt up and one 20 pt up, with the
        // spacer style of an 8 pt mark, a 2 pt inset and no slop, so the mark's bottom is 20 pt up. Expected: the
        // press 19.5 pt up resizes and the press 20 pt up does not. Why: the handle is the edge below the mark, so it
        // ends where the mark begins, rather than at half the height of the spacer as the old strip did.
        let bounds = Self.spacerBounds
        let below = CGPoint(x: bounds.maxX - 1, y: 19.5)
        let atMark = CGPoint(x: bounds.maxX - 1, y: 20)
        #expect(EditMarkGeometry.grips(at: below, in: bounds, isSpacer: true, style: Self.spacerStyle))
        #expect(!EditMarkGeometry.grips(at: atMark, in: bounds, isSpacer: true, style: Self.spacerStyle))
    }

    @Test("the handle of a spacer stops where its own mark starts, whatever the size of the mark")
    func spacerHandleFollowsTheSizeOfItsMark() {
        // Input: a press 1 pt in from the right edge of a 16 by 30 spacer, 19 pt up, first with the spacer style of an
        // 8 pt mark and then with a 10 pt mark, both with no slop. Expected: the press resizes with the 8 pt mark,
        // whose bottom is 20 pt up, and does not with the 10 pt mark, whose bottom is 18 pt up. Why: the handle takes
        // its height from the style of the mark, so the size of the mark decides where the handle ends.
        let bounds = Self.spacerBounds
        let press = CGPoint(x: bounds.maxX - 1, y: 19)
        let taller = EditMarkStyle(size: 10, inset: 2, hitSlop: 0)
        #expect(EditMarkGeometry.grips(at: press, in: bounds, isSpacer: true, style: Self.spacerStyle))
        #expect(!EditMarkGeometry.grips(at: press, in: bounds, isSpacer: true, style: taller))
    }

    @Test("with the slop of its mark, a spacer's handle never resizes where the mark removes")
    func aSpacerHandleNeverResizesWhereItsMarkRemoves() {
        // Input: every point of a half point lattice over a 16 by 30 spacer whose style has an 8 pt mark, a 2 pt inset
        // and 3 pt of slop. Expected: no press both resizes and removes, and some press resizes. Why: the slop of the
        // mark reaches down into the handle, so the mark has to win that overlap, since one press may only do one job.
        // The second expectation keeps the sweep from passing on a handle that never resizes.
        let bounds = Self.spacerBounds
        let style = EditMarkStyle(size: 8, inset: 2, hitSlop: 3)
        let points = latticePoints(in: bounds)
        let both = points.filter { point in
            EditMarkGeometry.grips(at: point, in: bounds, isSpacer: true, style: style)
                && EditMarkGeometry.removes(at: point, in: bounds, style: style)
        }
        let someResize = points.contains { point in
            EditMarkGeometry.grips(at: point, in: bounds, isSpacer: true, style: style)
        }
        #expect(both.isEmpty, "\(both.count) presses both resize and remove")
        #expect(someResize, "no press resizes the spacer")
    }

    @Test("a spacer shorter than its mark has no handle, so no press on its edge resizes it")
    func aSpacerShorterThanItsMarkHasNoHandle() {
        // Input: every point of a half point lattice over a 16 by 6 spacer, whose 8 pt mark and 2 pt inset reach down
        // past its bottom edge, with the spacer style of no slop. Expected: no press resizes it. Why: the bottom of the
        // mark lies below the spacer, so no edge lies below the mark to be a handle, and a handle that came out with a
        // negative height must not turn into a strip that still resizes.
        let bounds = CGRect(x: 0, y: 0, width: 16, height: 6)
        let points = latticePoints(in: bounds)
        let resizes = points.contains { point in
            EditMarkGeometry.grips(at: point, in: bounds, isSpacer: true, style: Self.spacerStyle)
        }
        #expect(!resizes)
    }

    @Test("a press past the right edge of the bounds resizes nothing")
    func aPressOutsideTheBoundsResizesNothing() {
        // Input: a press 1 pt right of the right edge of a 100 by 32 item and of a 16 pt spacer, both low.
        // Expected: neither press resizes. Why: the hit area stops at the right edge of the bounds, so a press
        // outside an overlay belongs to whatever is beside it.
        let item = Self.itemBounds
        let pastItem = CGPoint(x: item.maxX + 1, y: 8)
        #expect(!EditMarkGeometry.grips(at: pastItem, in: item, isSpacer: false, style: Self.itemStyle))
        let spacer = Self.spacerBounds
        let pastSpacer = CGPoint(x: spacer.maxX + 1, y: 8)
        #expect(!EditMarkGeometry.grips(at: pastSpacer, in: spacer, isSpacer: true, style: Self.spacerStyle))
    }
}
