import AppKit
import TouchbaraCore

/// The Settings row of the status menu, which opens the Settings window. It sits right under Edit Bar, so it
/// continues that block instead of starting a block of its own.
enum SettingsMenuSection: StatusMenuSection {
    /// The row continues the block above it: no separator between it and Edit Bar.
    static var startsNewBlock: Bool {
        false
    }

    /// The one Settings row. It is always enabled: nothing about the run stops the window from opening.
    static func items(
        snapshot: StatusSnapshot, router: MenuRouter, actions: StatusMenuActions
    ) -> [NSMenuItem] {
        let item = StatusMenuBuilder.command(
            SettingsMenuEntry.title, key: SettingsMenuEntry.keyEquivalent, router: router
        ) {
            actions.openSettings()
        }
        return [item]
    }
}
