import AppKit
import TouchbaraCore

/// The Settings window: titled, closable and miniaturizable, never resizable, and kept alive after it closes so the
/// app shows the same window again. The app installs no main menu, so the window takes the Esc and Command-W keys
/// itself. Closing asks first while a change has not reached the bar: an unsaved Functions draft, or an unapplied look
/// on the Appearance tab. The sheet on this window answers Save or Apply, Discard or Keep Editing, and only the answers
/// that settle the change close it.
final class SettingsWindow: NSWindow {
    /// Builds the window around `tabs`, at the size of the tab it shows and titled with the name of that tab.
    init(tabs: SettingsTabViewController) {
        // The tabs are loaded before their size is read, since a tab sets the size it wants in `loadView`.
        _ = tabs.view
        super.init(
            contentRect: NSRect(origin: .zero, size: tabs.selectedContentSize),
            styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        // Closing the window does not release it: the next Settings shows this same window again.
        isReleasedWhenClosed = false
        contentViewController = tabs
        // The content view controller takes the content rect above and puts the size of its own view in it, which is
        // 500 by 500 until a tab has shown. The size of the tab that shows is set back here, so the window has the
        // size it will show from the moment it is built, and the frame it is placed with is that frame: a tab with a
        // height of its own, such as Appearance, is not shown clipped nor with empty space under it. The width never
        // changes with the tab, so only the height grows and shrinks between the tabs.
        setContentSize(tabs.selectedContentSize)
        // The window is titled before it is ever shown: the title is the name of the tab that shows now.
        title = titleOfSelectedTab(tabs)
    }

    required init?(coder: NSCoder) {
        fatalError("SettingsWindow is created in code only")
    }

    /// The name of the tab that shows now: the label of the selected tab item, and "" when no tab is selected. The
    /// tabs are loaded here, since their items exist only once the tab view is built, and the window is titled before
    /// it is shown.
    private func titleOfSelectedTab(_ tabs: SettingsTabViewController) -> String {
        _ = tabs.view
        let selected = tabs.selectedTabViewItemIndex
        guard tabs.tabViewItems.indices.contains(selected) else { return "" }
        return tabs.tabViewItems[selected].label
    }

    /// Closing the window, from the red button and from Command-W and Esc alike: while a change has not reached the bar,
    /// the sheet asks what to do with it and the window closes only once the change is settled. With no
    /// change held, or with content that is not the tabs, it closes at once. The window closes with `close()` and not
    /// with `performClose`, which is the method that asks and would ask again.
    override func performClose(_ sender: Any?) {
        guard let tabs = contentViewController as? SettingsTabViewController else {
            super.performClose(sender)
            return
        }
        tabs.confirmLeaving(on: self) { [weak self] in
            self?.close()
        }
    }

    /// Esc closes the window, the same as the red button.
    override func cancelOperation(_ sender: Any?) {
        performClose(sender)
    }

    /// Command-W closes the window. No main menu carries that key, so the window takes it itself. Only the four
    /// modifiers the rule reads are looked at, so Caps Lock leaves the key alone, and Command-Shift-W, Command-Option-W
    /// and Command-Control-W stay with the window's other handlers.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags
        let isClose = CloseWindowKeyRule.isClose(
            command: flags.contains(.command),
            shift: flags.contains(.shift),
            option: flags.contains(.option),
            control: flags.contains(.control),
            character: event.charactersIgnoringModifiers)
        guard isClose else {
            return super.performKeyEquivalent(with: event)
        }
        performClose(nil)
        return true
    }
}
