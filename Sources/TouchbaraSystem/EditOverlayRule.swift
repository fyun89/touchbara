/// Which marks and drags an edit overlay allows on a locked app tab. A locked tab's
/// buttons show no X and do not drag, and its tiles refuse drags. The overlay asks both questions on each draw and
/// each press, so a lock that changes while the overlay is on screen takes effect at once. Pure.
public enum EditOverlayRule {
    /// True when the overlay draws its X, and a press on it removes the item: a removable item on a group that is not
    /// locked.
    public static func showsRemoveMark(removable: Bool, locked: Bool) -> Bool {
        removable && !locked
    }

    /// True when a press that moves the mouse starts a drag: a draggable item on a group that is not locked.
    public static func allowsDrag(draggable: Bool, locked: Bool) -> Bool {
        draggable && !locked
    }
}
