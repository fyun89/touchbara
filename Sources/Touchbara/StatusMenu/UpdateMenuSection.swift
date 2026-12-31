import AppKit
import TouchbaraCore

/// The update block of the status menu: one row, "Update Available…", while the updater holds a found update. The
/// block takes its own place above Quit, so no row above it moves when an update shows up.
enum UpdateMenuSection: StatusMenuSection {
    /// The one row while the snapshot holds a found update, and no row at all otherwise.
    static func items(
        snapshot: StatusSnapshot, router: MenuRouter, actions: StatusMenuActions
    ) -> [NSMenuItem] {
        guard snapshot.updateFound else { return [] }
        let item = StatusMenuBuilder.command(UpdateWords.menuTitle, router: router) {
            actions.checkForUpdates()
        }
        item.image = SymbolImage.menuIcon(
            candidates: ["arrow.down.circle"], description: UpdateWords.menuTitle)
        return [item]
    }
}
