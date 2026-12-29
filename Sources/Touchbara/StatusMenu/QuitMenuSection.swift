import AppKit

/// The last block of the status menu: Quit, keyed to Command-Q.
enum QuitMenuSection: StatusMenuSection {
    /// The Quit row, keyed to Command-Q.
    static func items(
        snapshot: StatusSnapshot, router: MenuRouter, actions: StatusMenuActions
    ) -> [NSMenuItem] {
        let quit = StatusMenuBuilder.command("Quit Touchbara", key: "q", router: router) { actions.quit() }
        return [quit]
    }
}
