import AppKit

/// Runs the closure stored on a menu item. The status item controller keeps the router alive, because a menu item
/// holds its target weakly.
final class MenuRouter: NSObject {
    @objc func choose(_ sender: NSMenuItem) {
        (sender.representedObject as? MenuCommand)?.run()
    }
}

/// A closure stored on a menu item.
final class MenuCommand {
    let run: () -> Void

    init(_ run: @escaping () -> Void) {
        self.run = run
    }
}

/// Fills the status menu from a snapshot. It keeps no state: every open rebuilds the items, one block per
/// `StatusMenuSection`, in the order of `sections`.
enum StatusMenuBuilder {
    /// The sections in the order their rows appear in the menu, and the one place that names the section files.
    private static let sections: [any StatusMenuSection.Type] = [
        GroupsMenuSection.self, EditMenuSection.self, SettingsMenuSection.self,
        ToolsMenuSection.self, ProblemsMenuSection.self, UpdateMenuSection.self, QuitMenuSection.self
    ]

    static func fill(_ menu: NSMenu, snapshot: StatusSnapshot, router: MenuRouter, actions: StatusMenuActions)
    {
        menu.removeAllItems()
        // The snapshot decides which items are enabled, so the menu does not enable items on its own.
        menu.autoenablesItems = false
        for section in sections {
            let items = section.items(snapshot: snapshot, router: router, actions: actions)
            // A section with no rows adds nothing, so no empty separator shows for it.
            guard !items.isEmpty else { continue }
            // A section that starts a block of its own is separated from the rows above it.
            if !menu.items.isEmpty, section.startsNewBlock {
                menu.addItem(.separator())
            }
            items.forEach { menu.addItem($0) }
        }
    }

    /// One row that can be chosen: its title, its key equivalent and its state, with the closure a press runs.
    static func command(
        _ title: String, key: String = "", state: NSControl.StateValue = .off, router: MenuRouter,
        run: @escaping () -> Void
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(MenuRouter.choose(_:)), keyEquivalent: key)
        item.target = router
        item.representedObject = MenuCommand(run)
        item.state = state
        return item
    }

    /// A line of text that cannot be chosen.
    static func label(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }
}
