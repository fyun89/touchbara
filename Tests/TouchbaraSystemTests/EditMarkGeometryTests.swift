import CoreGraphics
import Testing

@testable import TouchbaraSystem

@Suite("Where the remove mark sits and which presses remove an item")
struct EditMarkGeometryTests {
    private let item = EditMarkStyle(size: 14, inset: 3, hitSlop: 3)
    private let spacer = EditMarkStyle(size: 8, inset: 2, hitSlop: 0)
    private let itemBounds = CGRect(x: 0, y: 0, width: 100, height: 30)
    private let spacerBounds = CGRect(x: 0, y: 0, width: 12, height: 30)

    @Test("the mark sits in the top right corner, inset from the right and top edges")
    func markSitsInTheCorner() {
        // Input: a 100 by 30 item and the item style. Expected: a 14 pt square, 3 pt from the right and top edges.
        let expected = CGRect(x: 83, y: 13, width: 14, height: 14)
        #expect(EditMarkGeometry.markRect(in: itemBounds, style: item) == expected)
    }

    @Test("an item's mark also takes a press up to its hit slop outside it")
    func itemHasHitSlop() {
        // Input: a press 2 pt left of the mark, and one 5 pt left of it. Expected: the first removes the item, the
        // second does not, since the slop is 3 pt.
        let mark = EditMarkGeometry.markRect(in: itemBounds, style: item)
        let near = CGPoint(x: mark.minX - 2, y: mark.midY)
        let far = CGPoint(x: mark.minX - 5, y: mark.midY)
        #expect(EditMarkGeometry.removes(at: near, in: itemBounds, style: item))
        #expect(!EditMarkGeometry.removes(at: far, in: itemBounds, style: item))
    }

    @Test("a spacer's mark is smaller and has no hit slop, so a press just outside it drags the spacer")
    func spacerHasNoSlop() {
        // Input: a 12 pt spacer, a press 0.5 pt left of its mark, and a press on the mark. Expected: only the press on
        // the mark removes the spacer.
        let mark = EditMarkGeometry.markRect(in: spacerBounds, style: spacer)
        #expect(mark == CGRect(x: 2, y: 20, width: 8, height: 8))
        let justOutside = CGPoint(x: mark.minX - 0.5, y: mark.midY)
        let onMark = CGPoint(x: mark.midX, y: mark.midY)
        #expect(!EditMarkGeometry.removes(at: justOutside, in: spacerBounds, style: spacer))
        #expect(EditMarkGeometry.removes(at: onMark, in: spacerBounds, style: spacer))
    }

    @Test("a press on the lower part of a spacer drags it, since its mark is at the top")
    func spacerLowerPartDrags() {
        // Input: a press low in a 12 pt spacer, away from the mark. Expected: no removal, so the press starts a drag.
        #expect(!EditMarkGeometry.removes(at: CGPoint(x: 6, y: 4), in: spacerBounds, style: spacer))
    }
}
