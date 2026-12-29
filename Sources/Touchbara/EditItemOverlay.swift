import AppKit
import TouchbaraCore
import TouchbaraSystem

/// Covers one item of the bar, or one entry of the popup, while edit mode is on. It takes every mouse event, so the
/// item underneath never reacts. A press on the X removes a bar item that can be removed. A press on the resize grip of
/// a bar item resizes it once the pointer has moved far enough. A drag from elsewhere on the item starts an AppKit
/// drag, which the bar takes as a move or as a new item. A locked app tab shows no X and starts no drag, and a tile
/// that would swap with this bar item draws the swap outline. Main thread only.
final class EditItemOverlay: NSView, NSDraggingSource {
    private let payload: EditPayload
    private let removable: Bool
    private let draggable: Bool
    private let outlined: Bool
    private let markStyle: EditMarkStyle
    private let editor: EditBarDelegate
    /// The item view under the overlay. It fades during its own drag, and it gives the picture the drag carries.
    private weak var covered: NSView?
    /// Where the mouse went down, until a drag starts or the mouse comes up.
    private var pressPoint: NSPoint?
    /// Where a press on the grip went down, in the bar's layer, until the mouse comes up. A resize reports its
    /// movement from there, in the layer's points, since the overlay itself moves as the item is resized
    /// and the layer does not.
    private var gripPressPoint: NSPoint?
    /// True once a press on the grip has moved far enough to resize the item, until the mouse comes up or the overlay
    /// leaves the bar.
    private var isResizing = false
    /// Keeps this overlay alive until its drag ends. A rebuild can take the overlay out of the bar while the drag is
    /// still running, and AppKit reports the end of the drag to its source.
    private var retainedForDrag: EditItemOverlay?

    init(
        payload: EditPayload, covering view: NSView, removable: Bool, draggable: Bool, outlined: Bool,
        markStyle: EditMarkStyle, editor: EditBarDelegate
    ) {
        self.payload = payload
        self.removable = removable
        self.draggable = draggable
        self.outlined = outlined
        self.markStyle = markStyle
        self.editor = editor
        covered = view
        super.init(frame: view.frame)
        syncAppBadge(of: view)
    }

    required init?(coder: NSCoder) {
        fatalError("EditItemOverlay is created in code only")
    }

    /// Covers `view` from now on. A resize builds the item's view again while its press goes on, and the overlay that
    /// holds the press stays, so the picture of a later drag and the fade of its item read the view it covers.
    func cover(_ view: NSView) {
        covered = view
        syncAppBadge(of: view)
    }

    /// Brings the look of this overlay in step with the editor after a change of the draft. The lock, the grip and
    /// the swap outline are read from the editor on each draw, so the badge of the covered item, the grip's tracking
    /// area and the redraw wait here. A grip can appear on an overlay that survives a reposition, and its tracking
    /// area is built only where a grip exists, so the area is rebuilt here.
    func refresh() {
        if let covered {
            syncAppBadge(of: covered)
        }
        if hasGrip {
            window?.acceptsMouseMovedEvents = true
        }
        updateTrackingAreas()
        needsDisplay = true
    }

    /// The remove mark owns the top right corner, so while this overlay draws the mark the app badge of the bar item it
    /// covers is hidden. The badge keeps its room in the title, so the bar's layout is the same in edit mode. A locked
    /// tab draws no mark, so its badges show, as they do on the bar.
    private func syncAppBadge(of view: NSView) {
        guard removable, let button = view as? BarButton else { return }
        button.showsBadge = !showsRemoveMark
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // Mouse moves reach the grip's tracking area only while its window takes them, as the group picker's does.
        if hasGrip {
            window?.acceptsMouseMovedEvents = true
        }
        if window == nil {
            leftBarMidPress()
        }
    }

    /// The overlay has left its window: the bar took it out, or the bar left the window. When that happens during a
    /// resize, the mouse-up never reaches this overlay, so the editor is told the resize is over. The editor hears
    /// of it after the bar's current update, since the removal happens inside that update, and a change made from
    /// inside it would re-enter the bar's layout.
    private func leftBarMidPress() {
        guard isResizing, let id = barItemID else {
            return
        }
        isResizing = false
        gripPressPoint = nil
        let editor = editor
        DispatchQueue.main.async {
            editor.resizeAbandoned(id)
        }
    }

    /// Keeps the grip's tracking area in step with the overlay. The bar's window is never key, so the grip sets its
    /// resize cursor from a tracking area, as the bar's hover does. That area stays active while another app is active.
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in Array(trackingAreas) {
            removeTrackingArea(area)
        }
        guard hasGrip else { return }
        let options: NSTrackingArea.Options = [
            .activeAlways, .mouseEnteredAndExited, .mouseMoved, .inVisibleRect
        ]
        addTrackingArea(NSTrackingArea(rect: bounds, options: options, owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) {
        showResizeCursor(at: event)
    }

    override func mouseMoved(with event: NSEvent) {
        showResizeCursor(at: event)
    }

    override func mouseExited(with event: NSEvent) {
        NSCursor.arrow.set()
    }

    override func draw(_ dirtyRect: NSRect) {
        if outlined {
            drawOutline()
        }
        if isSwapTarget {
            drawSwapOutline()
        }
        if showsRemoveMark {
            drawRemoveMark()
        }
        if hasGrip {
            drawResizeGrip()
        }
    }

    override func mouseDown(with event: NSEvent) {
        // The overlay takes the mouse, so the hover label of the item underneath ends here and stays gone.
        BarTooltip.shared.hide()
        let point = convert(event.locationInWindow, from: nil)
        if showsRemoveMark, case .barItem(let id) = payload,
            EditMarkGeometry.removes(at: point, in: bounds, style: markStyle)
        {
            editor.removeItem(id)
            return
        }
        if isOnGrip(point) {
            gripPressPoint = layerPoint(of: event)
            return
        }
        pressPoint = point
    }

    override func mouseDragged(with event: NSEvent) {
        if let grip = gripPressPoint {
            dragGrip(from: grip, with: event)
            return
        }
        guard EditOverlayRule.allowsDrag(draggable: draggable, locked: editor.isLocked),
            let start = pressPoint
        else { return }
        let point = convert(event.locationInWindow, from: nil)
        let dx = point.x - start.x
        let dy = point.y - start.y
        let threshold = BarTheme.editDragThreshold
        guard dx * dx + dy * dy >= threshold * threshold else { return }
        pressPoint = nil
        beginDrag(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        pressPoint = nil
        gripPressPoint = nil
        if isResizing {
            isResizing = false
            editor.resizeEnded()
        }
    }

    func draggingSession(
        _ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation {
        .move
    }

    func draggingSession(
        _ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation
    ) {
        covered?.alphaValue = 1
        alphaValue = 1
        editor.dragEnded()
        retainedForDrag = nil
    }

    /// Starts the drag. The picture is taken before the item fades, and the editor learns what is dragged.
    private func beginDrag(with event: NSEvent) {
        let writer = NSPasteboardItem()
        _ = writer.setString("edit", forType: EditPayload.pasteboardType)
        let dragging = NSDraggingItem(pasteboardWriter: writer)
        dragging.setDraggingFrame(bounds, contents: dragImage())
        editor.dragBegan(payload)
        covered?.alphaValue = 0
        alphaValue = 0
        retainedForDrag = self
        _ = beginDraggingSession(with: [dragging], event: event, source: self)
    }

    /// A picture of the item as it looks now.
    private func dragImage() -> NSImage? {
        let source: NSView = covered ?? self
        guard let rep = source.bitmapImageRepForCachingDisplay(in: source.bounds) else { return nil }
        source.cacheDisplay(in: source.bounds, to: rep)
        let image = NSImage(size: source.bounds.size)
        image.addRepresentation(rep)
        return image
    }

    private func drawRemoveMark() {
        let mark = EditMarkGeometry.markRect(in: bounds, style: markStyle)
        BarTheme.editMarkFill.setFill()
        NSBezierPath(ovalIn: mark).fill()
        let inner = mark.insetBy(dx: BarTheme.editMarkCrossInset, dy: BarTheme.editMarkCrossInset)
        let cross = NSBezierPath()
        cross.move(to: NSPoint(x: inner.minX, y: inner.minY))
        cross.line(to: NSPoint(x: inner.maxX, y: inner.maxY))
        cross.move(to: NSPoint(x: inner.minX, y: inner.maxY))
        cross.line(to: NSPoint(x: inner.maxX, y: inner.minY))
        cross.lineWidth = BarTheme.editMarkLineWidth
        BarTheme.editMarkStroke.setStroke()
        cross.stroke()
    }

    /// The swap outline: the insertion blue on the button a tile would swap with, on the button's own inset and corner
    /// radius.
    private func drawSwapOutline() {
        let inset = BarTheme.editOutlineInset
        let radius = BarTheme.buttonCornerRadius
        let path = NSBezierPath(
            roundedRect: bounds.insetBy(dx: inset, dy: inset), xRadius: radius, yRadius: radius)
        path.lineWidth = BarTheme.insertionMarkerWidth
        BarTheme.swapTargetStroke.setStroke()
        path.stroke()
    }

    /// A dashed outline, so that a spacer can be seen and grabbed.
    private func drawOutline() {
        let inset = BarTheme.editOutlineInset
        let radius = BarTheme.editOutlineRadius
        let path = NSBezierPath(
            roundedRect: bounds.insetBy(dx: inset, dy: inset), xRadius: radius, yRadius: radius)
        path.lineWidth = BarTheme.editOutlineLineWidth
        let dash = BarTheme.editOutlineDash
        path.setLineDash(dash, count: dash.count, phase: 0)
        BarTheme.editOutline.setStroke()
        path.stroke()
    }

    /// The id of the bar item under this overlay, or nil for a popup entry.
    private var barItemID: String? {
        if case .barItem(let id) = payload {
            return id
        }
        return nil
    }

    /// The X of this overlay: a removable bar item on a group that is not locked.
    private var showsRemoveMark: Bool {
        EditOverlayRule.showsRemoveMark(removable: removable, locked: editor.isLocked)
    }

    /// True when a tile dragged over the bar would swap with the bar item under this overlay.
    private var isSwapTarget: Bool {
        guard let id = barItemID else { return false }
        return editor.swapTargetID == id
    }

    /// A bar item has a resize grip only when the editor says it has one (`EditBarDelegate.showsResizeGrip`): its id
    /// names one item of the draft, its group is not locked, and the bar draws the item at its stored width. A popup
    /// entry has none. The switch and the pin get no overlay at all.
    private var hasGrip: Bool {
        guard let id = barItemID else { return false }
        return editor.showsResizeGrip(id)
    }

    /// Whether the bar item under this overlay is a spacer, whose grip is the whole right edge below its mark. The
    /// item is read from the editor's items, the draft the bar is built from.
    private var isSpacer: Bool {
        guard let id = barItemID else { return false }
        return editor.items.first { $0.id == id }?.kind == .spacer
    }

    /// True when `point` presses the resize grip: the grip's press area, outside the remove mark.
    private func isOnGrip(_ point: NSPoint) -> Bool {
        guard hasGrip else { return false }
        return EditMarkGeometry.grips(at: point, in: bounds, isSpacer: isSpacer, style: markStyle)
    }

    /// The resize grip: a rounded strip low on the right edge, clear of the remove mark at the usual bar
    /// heights. At the shortest bar its top can lie under the mark, where the mark removes the item.
    private func drawResizeGrip() {
        let grip = EditMarkGeometry.gripRect(in: bounds, isSpacer: isSpacer)
        let radius = BarTheme.editGripRadius
        BarTheme.editGripFill.setFill()
        NSBezierPath(roundedRect: grip, xRadius: radius, yRadius: radius).fill()
    }

    /// A press on the grip resizes the item once the pointer has moved the threshold. Each movement is reported from
    /// where the press began, in the bar's layer, so the overlay can move as the item is resized.
    private func dragGrip(from start: NSPoint, with event: NSEvent) {
        let point = layerPoint(of: event)
        if !isResizing {
            let reached = ResizeGripPress.startsResize(
                from: start, to: point, threshold: BarTheme.editDragThreshold)
            guard reached, let id = barItemID else { return }
            isResizing = true
            editor.resizeBegan(id)
        }
        editor.resizeMoved(dx: ResizeGripPress.horizontalMovement(from: start, to: point))
    }

    /// The pointer's place in the bar's layer, the view this overlay sits in. The layer's points are
    /// the drawn-bar points the layout works in, so a press and a move taken here measure a drag in those
    /// points at any scale, and they stay where the pointer was when the overlay moves.
    private func layerPoint(of event: NSEvent) -> NSPoint {
        (superview ?? self).convert(event.locationInWindow, from: nil)
    }

    /// The resize cursor over the grip's press area, and the arrow everywhere else on the overlay.
    private func showResizeCursor(at event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if isOnGrip(point) {
            NSCursor.resizeLeftRight.set()
        } else {
            NSCursor.arrow.set()
        }
    }
}
