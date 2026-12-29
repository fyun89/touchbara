import AppKit

/// The edit rows of the status menu: "Edit Bar" starts edit mode, and the same row reads "Save" while editing, which
/// saves the draft and ends edit mode, also while the bar is hidden.
enum EditMenuSection: StatusMenuSection {
    /// The one edit row of the current state.
    static func items(
        snapshot: StatusSnapshot, router: MenuRouter, actions: StatusMenuActions
    ) -> [NSMenuItem] {
        [editItem(snapshot, router: router, actions: actions)]
    }

    /// "Edit Bar" starts edit mode when the config loads and no full screen window covers the bar. While editing, the
    /// same item reads "Save": it saves the draft and ends edit mode, also while the bar is hidden and the popup is
    /// out of sight.
    private static func editItem(
        _ snapshot: StatusSnapshot, router: MenuRouter, actions: StatusMenuActions
    ) -> NSMenuItem {
        if snapshot.editing {
            return StatusMenuBuilder.command("Save", router: router) { actions.finishEditing() }
        }
        let item = StatusMenuBuilder.command("Edit Bar", router: router) { actions.startEditing() }
        item.isEnabled = snapshot.canEdit
        return item
    }
}
