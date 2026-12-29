import CoreGraphics

/// The size and placement of an edit overlay's remove mark, and how far a press may miss the mark and still remove the
/// item. Each kind of item has its own style, so the app supplies the numbers. Pure.
public struct EditMarkStyle: Equatable, Sendable {
    /// Side of the round mark.
    public let size: CGFloat
    /// Gap between the mark and the top and right edges of the item.
    public let inset: CGFloat
    /// How far outside the mark a press still counts as a press on it. Zero means only a press on the mark removes.
    public let hitSlop: CGFloat

    public init(size: CGFloat, inset: CGFloat, hitSlop: CGFloat) {
        self.size = size
        self.inset = inset
        self.hitSlop = hitSlop
    }
}

public enum EditMarkGeometry {
    /// The mark in the top right corner of `bounds`. Bounds use the unflipped coordinates of an AppKit view.
    public static func markRect(in bounds: CGRect, style: EditMarkStyle) -> CGRect {
        CGRect(
            x: bounds.maxX - style.size - style.inset, y: bounds.maxY - style.size - style.inset,
            width: style.size, height: style.size)
    }

    /// True when a press at `point` removes the item: it lands on the mark, or within the style's slop of it, except
    /// where the drawn grip lies. The grip wins over the slop, so a press on the grip resizes the item instead. The
    /// mark's own box always removes, even where the grip lies under it at a short bar.
    public static func removes(at point: CGPoint, in bounds: CGRect, style: EditMarkStyle) -> Bool {
        let mark = markRect(in: bounds, style: style)
        if mark.contains(point) { return true }
        let slop = mark.insetBy(dx: -style.hitSlop, dy: -style.hitSlop)
        return slop.contains(point) && !gripRect(in: bounds, isSpacer: false).contains(point)
    }
}

extension EditMarkGeometry {
    /// How wide the grip of an item is, a strip rather than a square.
    private static let itemGripWidth: CGFloat = 2
    /// How tall the grip of an item is.
    private static let itemGripHeight: CGFloat = 14
    /// How far the right edge of the grip of an item sits inside the right edge of the bounds.
    private static let gripEdgeGap: CGFloat = 4
    /// The fraction of the height the grip of an item is centred on: a quarter of the way up, which is in the lower
    /// half of the bounds, the half the remove mark of the top right corner does not reach.
    private static let gripCentreFraction: CGFloat = 0.25
    /// The width of the hit area of an item's grip, wider than the 2 pt grip itself so a press may miss the grip.
    private static let itemHitWidth: CGFloat = 8
    /// The width of a spacer's handle: its whole right 4 pt edge below its mark. A spacer is only 16 pt wide, so the
    /// handle is the edge rather than a strip inside it, and it reaches up to the bottom of the mark
    private static let spacerHandleWidth: CGFloat = 4

    /// The resize grip of `bounds`: the strip a press drags to resize an overlay. An item and a spacer draw the same
    /// strip. Bounds use the unflipped coordinates of an AppKit view, so y grows up and the remove mark
    /// sits at the top right corner. The grip is placed low on the right edge, below that mark at the usual bar
    /// heights. At the shortest bar its lower part can reach under the mark, where the mark's box removes (see
    /// `removes(at:in:style:)`). The strip is 2 pt wide and 14 pt tall, its right edge 2 pt inside the right edge of
    /// the bounds, and its middle a quarter of the height up. The presses that resize are the hit area of
    /// `grips(at:in:isSpacer:style:)`, which is wider than this strip.
    ///
    /// - Parameters:
    ///   - bounds: the bounds the overlay fills, in unflipped AppKit coordinates.
    ///   - isSpacer: whether the overlay is a spacer. A spacer draws the same strip as an item, so the rect is the
    ///     same for both.
    /// - Returns: the rect the grip draws in.
    public static func gripRect(in bounds: CGRect, isSpacer: Bool) -> CGRect {
        let centreY = bounds.minY + bounds.height * gripCentreFraction
        return CGRect(
            x: bounds.maxX - gripEdgeGap, y: centreY - itemGripHeight / 2, width: itemGripWidth,
            height: itemGripHeight)
    }

    /// True when a press at `point` resizes the overlay: it lands on the hit area of the grip of `bounds` and does not
    /// remove the item (see `removes(at:in:style:)`), so one press never does both jobs. The area is the grip widened
    /// to `8` pt for an item, and for a spacer its handle, the whole 4 pt right edge from the bottom of the bounds up
    /// to the bottom of its mark. Either is grown by the slop of the style on every side and clipped to the bounds, so
    /// a press outside an overlay belongs to whatever is beside it. Membership follows `CGRect.contains(_:)`, whose
    /// left and bottom edges are inclusive and whose right and top edges are not. A clipping that leaves no overlap at
    /// all holds no point, so such a press answers false.
    ///
    /// - Parameters:
    ///   - point: where the pointer pressed, in the coordinates of `bounds`.
    ///   - bounds: the bounds the overlay fills, in unflipped AppKit coordinates.
    ///   - isSpacer: whether the overlay is a spacer, which has its own grip shape.
    ///   - style: the style the app gives this kind of overlay, which carries the slop of the press.
    /// - Returns: true when the press resizes the overlay.
    public static func grips(
        at point: CGPoint, in bounds: CGRect, isSpacer: Bool, style: EditMarkStyle
    ) -> Bool {
        guard !removes(at: point, in: bounds, style: style) else { return false }
        let zone = isSpacer ? spacerHandle(in: bounds, style: style) : itemHitZone(in: bounds)
        let area = zone.insetBy(dx: -style.hitSlop, dy: -style.hitSlop)
        return area.intersection(bounds).contains(point)
    }

    /// The zone of an item's grip that a press may land in before the slop: the grip widened to `itemHitWidth` at its
    /// right edge.
    private static func itemHitZone(in bounds: CGRect) -> CGRect {
        let grip = gripRect(in: bounds, isSpacer: false)
        return CGRect(x: bounds.maxX - itemHitWidth, y: grip.minY, width: itemHitWidth, height: grip.height)
    }

    /// The handle of a spacer: its whole right edge from the bottom of `bounds` up to the bottom of its mark. The
    /// mark's bottom comes from `markRect(in:style:)`, so the size of the mark decides where the handle ends. A mark
    /// that reaches below the bottom of the bounds leaves no edge under it, so the handle is then empty.
    private static func spacerHandle(in bounds: CGRect, style: EditMarkStyle) -> CGRect {
        let markBottom = markRect(in: bounds, style: style).minY
        return CGRect(
            x: bounds.maxX - spacerHandleWidth, y: bounds.minY, width: spacerHandleWidth,
            height: max(0, markBottom - bounds.minY))
    }
}
