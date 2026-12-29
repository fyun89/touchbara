import AppKit
import TouchbaraCore

/// The group rows of the status menu: one row per group, in config order, with the group's icon, its key
/// equivalent and a check on the group the bar shows. The app row follows them while the app in front has a
/// preset.
enum GroupsMenuSection: StatusMenuSection {
    /// One row per group, from Core's `GroupMenuEntries`, then the app row from Core's `AppViewMenuEntry` when
    /// the app in front has a preset. The rows are disabled while editing, when the group changes only in the
    /// edit popup.
    static func items(
        snapshot: StatusSnapshot, router: MenuRouter, actions: StatusMenuActions
    ) -> [NSMenuItem] {
        let entries = GroupMenuEntries.make(
            groups: snapshot.groups, selected: snapshot.selectedGroup, editing: snapshot.editing)
        var items = entries.map { entry in
            let state: NSControl.StateValue = entry.isChecked ? .on : .off
            let item = StatusMenuBuilder.command(
                entry.title, key: entry.keyEquivalent, state: state, router: router
            ) {
                actions.selectGroup(entry.id)
            }
            item.isEnabled = entry.isEnabled
            item.image = SymbolImage.menuIcon(candidates: entry.symbolCandidates, description: entry.title)
            return item
        }
        let appEntry = AppViewMenuEntry.make(
            app: snapshot.appViewPreset, selected: snapshot.selectedGroup, editing: snapshot.editing)
        if let appEntry {
            items.append(appItem(appEntry, router: router, actions: actions))
        }
        return items
    }

    /// The app row: the app's name with its icon, keyed Command-0, checked when the app view is on the bar.
    /// Choosing it shows the app view.
    private static func appItem(
        _ entry: AppViewMenuEntry, router: MenuRouter, actions: StatusMenuActions
    ) -> NSMenuItem {
        let state: NSControl.StateValue = entry.isChecked ? .on : .off
        let item = StatusMenuBuilder.command(
            entry.title, key: entry.keyEquivalent, state: state, router: router
        ) {
            actions.selectGroup(.appView)
        }
        item.isEnabled = entry.isEnabled
        item.image = ButtonItemFactory.appIcon(bundleID: entry.bundleID)
        return item
    }
}
