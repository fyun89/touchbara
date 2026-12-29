import AppKit
import CoreGraphics
import TouchbaraCore

/// The inventory popup above the bar. It never activates the app, but it may become key, so that Esc reaches edit
/// mode. Its level is the bar's level, so the Dock draws over it the same way it draws over the bar. Main thread only.
final class EditPopupPanel: NSPanel {
    /// Where Esc goes. Held weakly: the coordinator owns edit mode, and edit mode owns this panel's content.
    weak var commands: EditCommands?
    /// The groups of the group tabs in tab order, which Command-1 to Command-9 choose from. Empty while the strip does
    /// not show, so no key chooses a tab then. The popup controller sets it with each placement.
    var tabGroups: [GroupID] = []

    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        false
    }

    override func cancelOperation(_ sender: Any?) {
        commands?.escape()
    }

    /// Command-1 to Command-9 choose a group tab while the popup is key, since the strip itself never becomes
    /// key. Command with Option, Control or Shift chooses no tab. A key that chooses no tab goes on to the usual
    /// handling.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let characters = event.charactersIgnoringModifiers ?? ""
        let flags = event.modifierFlags
        let command = flags.contains(.command) && flags.isDisjoint(with: [.option, .control, .shift])
        guard let index = GroupTabs.index(forKey: characters, command: command, groupCount: tabGroups.count)
        else {
            return super.performKeyEquivalent(with: event)
        }
        commands?.showGroup(tabGroups[index])
        return true
    }

    static func make(commands: EditCommands) -> EditPopupPanel {
        let panel = EditPopupPanel(
            contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)
        panel.commands = commands
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) - 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.hasShadow = false
        panel.isOpaque = true
        panel.backgroundColor = BarTheme.popupBackground
        panel.appearance = NSAppearance(named: .darkAqua)
        return panel
    }
}
