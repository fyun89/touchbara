import AppKit

/// The tools of the status menu: the window nudger and the mini screen, which show their on or off
/// state, and the row that opens the config folder.
enum ToolsMenuSection: StatusMenuSection {
    /// The nudger row and the mini screen row with their states, then the row that opens the config folder.
    static func items(
        snapshot: StatusSnapshot, router: MenuRouter, actions: StatusMenuActions
    ) -> [NSMenuItem] {
        let nudger = StatusMenuBuilder.command(
            "Window Nudger", state: snapshot.nudgerOn ? .on : .off, router: router
        ) {
            actions.toggleNudger()
        }
        let miniScreen = StatusMenuBuilder.command(
            "Mini Screen", state: snapshot.miniScreenOn ? .on : .off, router: router
        ) {
            actions.toggleMiniScreen()
        }
        let configFolder = StatusMenuBuilder.command("Open Config Folder", router: router) {
            actions.openConfigFolder()
        }
        return [nudger, miniScreen, configFolder]
    }
}
