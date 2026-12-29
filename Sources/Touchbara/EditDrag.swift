import AppKit
import TouchbaraCore

/// What a drag in edit mode carries: an item already on the bar, or an entry of the popup's inventory.
enum EditPayload: Equatable {
    case barItem(id: String)
    case inventory(index: Int)
    /// A press on the resize grip of a bar item. A resize never starts an AppKit drag: the editor tracks it in `drag`.
    case resize(id: String)

    /// The pasteboard type that marks a drag as an edit-mode drag. A drop reads the drag state, not the pasteboard.
    static let pasteboardType = NSPasteboard.PasteboardType("dev.touchbara.edit-item")
}

/// One drag in progress: what it carries, the draft as it was when it began, and for a popup item the index where
/// it would be inserted (nil while the bar would refuse it). A drag that does not land puts the draft back to `start`.
struct EditDrag {
    let payload: EditPayload
    let start: EditSession
    var insertion: Int?
    /// The bar item a popup tile would swap with while it hovers over that item of a full bar, or nil.
    var swapTarget: String?
}

/// The answer to the question that Esc and Cancel ask when the draft has changes.
enum EditAnswer: Equatable {
    case save
    case discard
    case keepEditing
}

/// What the bar and its overlays need from edit mode. `EditModeController` implements it.
protocol EditBarDelegate: AnyObject {
    /// The items of the group being edited, in draft order. The group switch is not one of them.
    var items: [BarItem] { get }
    /// Where a dragged popup item would go, or nil when none is previewed.
    var insertionIndex: Int? { get }
    /// True while the shown group is the locked app tab's copy: its buttons show no X, do not drag and show no grip.
    var isLocked: Bool { get }
    /// True when the bar item `id` of the shown group shows a resize grip (`EditSession.showsResizeGrip(barItemID:)`).
    func showsResizeGrip(_ id: String) -> Bool
    /// The id of the bar item a popup tile would swap with while it hovers over the bar, or nil. Its overlay draws the
    /// swap outline.
    var swapTargetID: String? { get }
    /// Removes an item from the group. Core keeps the item for later, in the popup, when its rules say so.
    func removeItem(_ id: String)
    /// A drag started, from a bar item or from the popup.
    func dragBegan(_ payload: EditPayload)
    /// A drag is over the bar at `x`. Returns true when a drop there would be taken.
    func dragMoved(toX x: CGFloat) -> Bool
    /// The drag left the bar, so a moved item goes back to where it was.
    func dragLeftBar()
    /// A drop at `x` on the bar. Returns true when the draft took it.
    func drop(atX x: CGFloat) -> Bool
    /// The drag ended. A drag that was not dropped puts the draft back.
    func dragEnded()
    /// A press on the resize grip of the bar item `id` has moved far enough to resize it.
    func resizeBegan(_ id: String)
    /// The resize grip has moved `dx` points, positive to the right, from where its press began. The movement is in
    /// the bar's layer points (drawn-bar points): on a scaled bar one of them is the bar's scale in screen points.
    /// The layer does not move as the item is resized, so a frame that moves with the item does not skew it.
    func resizeMoved(dx movedX: CGFloat)
    /// The mouse came up after a resize. The preview stays on the draft.
    func resizeEnded()
    /// The overlay of the bar item `id` left the bar while its resize went on, so its mouse-up never comes. The resize
    /// ends as a cancel.
    func resizeAbandoned(_ id: String)
    /// The id of the item being resized, or nil while no resize goes on.
    var resizingItemID: String? { get }
}

/// The buttons of the popup and its question. `EditModeController` implements it.
protocol EditCommands: AnyObject {
    func showGroup(_ group: GroupID)
    func resetGroup()
    func done()
    func escape()
    func answer(_ answer: EditAnswer)
}
