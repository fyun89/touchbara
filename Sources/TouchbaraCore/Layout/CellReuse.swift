/// When a bar layer may keep the views of an item it already shows, instead of building them again. Pure. The views were
/// built from the item they show, so they are kept only while the item is exactly the same.
public enum CellReuse {
    /// What a bar layer does with the views of an item when it lays the item out again.
    public enum Change: Equatable, Sendable {
        /// The shown views still match the item, so they are kept and glide to their new places.
        case keep
        /// The item being resized has changed, as a resize does to its width. Only its item view is built again. The
        /// overlay that holds the press is kept, so the press still ends on the bar where it began.
        case replaceItemView
        /// The views shown, if any, are removed, and new views are built for the item.
        case rebuild
    }

    /// True only when the item was shown before and is still equal to `next` in every field. A changed title, symbol,
    /// kind or width needs new views.
    public static func keepsViews(shown: BarItem?, next: BarItem) -> Bool {
        shown == next
    }

    /// What a layer does with the views `shown` holds for the item `next`, while the item `resizingID` is being
    /// resized (nil when no resize goes on). Views that still match are kept, as `keepsViews` says. A changed item
    /// that is the one being resized gets a new item view and keeps its overlay. Any other change rebuilds, as it
    /// always has, and an item that was not shown before is built with nothing to keep.
    public static func change(shown: BarItem?, next: BarItem, resizingID: String?) -> Change {
        if keepsViews(shown: shown, next: next) {
            return .keep
        }
        guard shown != nil, next.id == resizingID else {
            return .rebuild
        }
        return .replaceItemView
    }
}
