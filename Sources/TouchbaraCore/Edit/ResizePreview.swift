import CoreGraphics

/// What a resize drag shows of its draft for one movement of the pointer. Pure.
///
/// A preview is worked out from the draft as the drag began, never from the draft the last movement left. So the
/// answer for a movement does not depend on the path the pointer took: a drag that narrows and then comes back is
/// answered from the draft it began with. The answer that is the units the item started with shows that draft as it
/// began, which restores the item's own width: an Auto item stays Auto and a hand-set width keeps its exact
/// points. Any other answer writes the width of its units with `EditSession.resize(_:units:)`, and an answer the bar
/// cuts shows the bar-full refusal.
public struct ResizePreview: Equatable, Sendable {
    /// The draft to show: the draft as the drag began, or that draft with the item resized to the answer.
    public let draft: EditSession
    /// The refusal to show for this movement: `.barFull` when the bar cut the answer, and nil otherwise.
    public let refusal: EditRefusal?

    /// The preview of a drag that moved `movement` points from where its press began, for the item `id` of the shown
    /// group of `start`. The answer is `ResizeDrag.step` from the units the item started with: the movement counted
    /// in grid units, cut into the kind's range and where the bar has no more room. Narrowing is never refused.
    ///
    /// - Parameters:
    ///   - movement: how far the pointer moved in points since the press began, positive to the right.
    ///   - start: the draft as the drag began.
    ///   - id: the id of the item being resized, on the shown group of `start`.
    /// - Returns: the preview, or nil when the shown group holds no item with that id.
    public static func after(
        movedBy movement: CGFloat, from start: EditSession, id: String
    ) -> ResizePreview? {
        guard
            let item = start.items.first(where: { $0.id == id }),
            let startUnits = start.widthUnits(of: id),
            let maxUnits = start.maxUnits(for: id)
        else {
            return nil
        }
        let step = ResizeDrag.step(
            startUnits: startUnits, dx: movement, range: WidthUnits.unitRange(for: item.kind),
            maxUnits: maxUnits)
        let refusal: EditRefusal? = step.hitLimit ? .barFull : nil
        guard step.units != startUnits else {
            return ResizePreview(draft: start, refusal: refusal)
        }
        var draft = start
        let written = draft.resize(id, units: step.units)
        // The answer is never wider than `maxUnits`, the widest width `resize` takes, so the write is taken. Were it
        // refused, `resize` leaves the draft as the drag began, and the note says the bar is full.
        let note: EditRefusal? = written == .applied ? refusal : .barFull
        return ResizePreview(draft: draft, refusal: note)
    }
}
