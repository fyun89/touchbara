import AppKit
import TouchbaraCore

/// The Settings window: titled, closable and miniaturizable, never resizable, and kept alive after it closes so the
/// app shows the same window again. The app installs no main menu, so the window takes the Esc and Command-W keys
/// itself. Closing asks first while a change has not reached the bar: an unsaved Functions draft, or an unapplied look
/// on the Appearance tab. The sheet on this window answers Save or Apply, Discard or Keep Editing, and only the answers
/// that settle the change close it.
final class SettingsWindow: NSWindow {
    /// The visible frame of the screen the General tab fits to. It reads the screen the window is on, or the main
    /// screen when the window is on none. The probe puts a screen of another size in its place.
    var visibleScreenFrame: () -> NSRect? = { nil }

    /// The notification observers of the window, removed when the window goes away.
    private var observers: [NSObjectProtocol] = []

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
        visibleScreenFrame = { [weak self] in self?.screen?.visibleFrame ?? NSScreen.main?.visibleFrame }
        observeChangesThatNeedAFit()
    }

    required init?(coder: NSCoder) {
        fatalError("SettingsWindow is created in code only")
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    /// Fits the window again when its size changes while it is on screen, which is how the tabs resize it once a tab
    /// is chosen and the size settles, when it moves to another screen, and when the screens change. A window that is
    /// not on screen fits when it comes on screen, in `makeKeyAndOrderFront`.
    private func observeChangesThatNeedAFit() {
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: NSWindow.didResizeNotification, object: self, queue: nil) {
                [weak self] _ in
                self?.fitOnNextTurn()
            },
            center.addObserver(forName: NSWindow.didChangeScreenNotification, object: self, queue: nil) {
                [weak self] _ in
                self?.fitOnNextTurn()
            },
            center.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: nil
            ) { [weak self] _ in
                self?.fitOnNextTurn()
            }
        ]
    }

    /// Fits the window on the next turn of the main queue, and only while it is on screen. The size changes are posted
    /// while AppKit lays the window out, and a frame set inside that layout is undone by the layout and fitted again,
    /// in a loop. On the next turn the layout has settled, so the fit sets the frame once.
    private func fitOnNextTurn() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isVisible else { return }
            self.fitGeneralTab()
        }
    }

    /// Fits the General tab to the visible frame of its screen. The tab asks for the height the screen leaves under the
    /// title bar and toolbar, and it scrolls the rest. AppKit sizes the window to the height the tab asks for, and it
    /// sizes the window from constraints, so a frame set alone is undone by the next layout: the height is asked of the
    /// tab, and the frame is then placed to match it. The window keeps its width and its horizontal place. While the
    /// General tab shows, the window is placed inside the visible frame on a short screen. A screen the whole tab fits
    /// changes nothing, and the other tabs keep the size they are given.
    func fitGeneralTab() {
        guard let tabs = contentViewController as? SettingsTabViewController,
            let general = tabs.generalController,
            let visible = visibleScreenFrame()
        else { return }
        let chrome = frame.height - contentRect(forFrameRect: frame).height
        let tabSize = GeneralSettingsViewController.contentSize
        let contentHeight = SettingsWindowFit.contentHeight(
            tabHeight: tabSize.height, chromeHeight: chrome, visibleScreenHeight: visible.height)
        let asked = NSSize(width: tabSize.width, height: contentHeight)
        if general.preferredContentSize != asked {
            general.preferredContentSize = asked
        }
        guard tabs.showsGeneralTab else { return }
        let fitted = SettingsWindowFit.frame(
            of: frame, tabHeight: tabSize.height, chromeHeight: chrome, visible: visible)
        guard fitted != frame else { return }
        setFrame(fitted, display: true)
    }

    /// The window comes on screen and fits the screen it comes on. The General tab opens at its top through its own
    /// `viewWillAppear`, which AppKit calls when the tab is chosen and when the window is shown again.
    override func makeKeyAndOrderFront(_ sender: Any?) {
        fitGeneralTab()
        super.makeKeyAndOrderFront(sender)
    }

    /// Keyboard focus that moves to a control brings the control into view, so a control below the fold of the General
    /// tab scrolls into view with the focus. The window hears every change of the first responder, so it asks the tabs.
    /// While the General tab is chosen, the focus the tab view hands back may be on a control below the fold, and the
    /// tab grants the focus to its first control instead, so the tab stays at its top.
    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        let tabs = contentViewController as? SettingsTabViewController
        let general = tabs?.generalController
        var target = responder
        if let control = responder as? NSView, let general {
            target = general.grantedFocus(for: control, duringChoice: tabs?.isChoosingGeneralTab ?? false)
        }
        let moved = super.makeFirstResponder(target)
        if moved, let control = target as? NSView {
            general?.revealControl(control)
        }
        return moved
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
