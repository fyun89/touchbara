import Foundation
import TouchbaraCore
import TouchbaraSystem

/// The resize drags of edit mode. A press on the grip of a bar item resizes it by whole units, one per 22 points the
/// pointer moves, and each movement shows its answer on the draft at once. The drag is `drag`, with the payload
/// `.resize(id:)`, and `drag.start` is the draft as the press began. Every movement shows the preview worked out from
/// that start (`ResizePreview`), so a cancel puts the draft back exactly as it was. The mouse coming up keeps the
/// preview. Any other end cancels it, and a cancelled preview is never saved (`ResizeEnding`). Main thread only.
extension EditModeController {
    /// The id of the bar item being resized, or nil while no resize goes on.
    var resizingItemID: String? {
        guard case .resize(let id)? = drag?.payload else {
            return nil
        }
        return id
    }

    /// A press on the grip of the bar item `id` has moved far enough to resize it. A drag still in progress goes back
    /// first, as a new drag does. An id that the shown group does not hold starts nothing.
    func resizeBegan(_ id: String) {
        if drag != nil {
            cancelDrag()
            onChange?()
        }
        guard let current = session, current.widthUnits(of: id) != nil else {
            return
        }
        drag = EditDrag(payload: .resize(id: id), start: current, insertion: nil)
    }

    /// The pointer has moved `movedX` points, positive to the right, since the press began. The draft shows the
    /// preview for that movement, and a movement that the bar cuts shows the bar-full note.
    func resizeMoved(dx movedX: CGFloat) {
        guard let current = drag, case .resize(let id) = current.payload,
            let preview = ResizePreview.after(movedBy: movedX, from: current.start, id: id)
        else {
            return
        }
        if preview.draft != session {
            session = preview.draft
            onChange?()
        }
        setMessage(preview.refusal.map { EditRefusalNote.text(for: $0) })
    }

    /// The mouse came up after a resize. The preview stays on the draft, and the bar-full note goes with the press.
    func resizeEnded() {
        endResize(.released)
    }

    /// The overlay of the bar item `id` left the bar while its press went on, so its mouse-up never comes. The resize
    /// ends as a cancel. The bar is changed here, after its update that removed the overlay has finished. Only a
    /// resize of `id` is ended, so a newer resize of another item is left alone.
    func resizeAbandoned(_ id: String) {
        guard resizingItemID == id else {
            return
        }
        cancelDrag()
        onChange?()
    }

    /// Ends the resize in progress as `ending` says: a release keeps the preview, and a cancel puts the draft back to
    /// where the press began. The drag is over, and the bar-full note goes with it. Nothing happens when no resize
    /// goes on.
    func endResize(_ ending: ResizeEnding) {
        guard let current = drag, case .resize = current.payload, let shown = session else {
            return
        }
        session = ending.draft(start: current.start, preview: shown)
        drag = nil
        setMessage(nil)
    }
}
