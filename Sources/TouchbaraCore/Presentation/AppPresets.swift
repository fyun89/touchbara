/// One entry of an app preset: the bar item to draw, the tooltip and the accessible name of that entry, and
/// whether the button keeps its title when labels are off or the view is compact. Pure data: the app draws the
/// item and performs its `BarItem.kind` when the button is pressed, and Core holds no window and posts no key.
public struct AppPresetButton: Equatable, Sendable {
    /// The bar item the app builds for this entry, a press button or a spacer.
    public let item: BarItem
    /// The tooltip and the accessible name of the button. A spacer has nothing to say and holds "".
    public let help: String
    /// True only for the buttons that type a word. The app keeps the word of such a button on the bar when labels
    /// are off or the view is compact; every other button shows only its symbol then.
    public let keepsTitle: Bool

    /// Creates one entry from its bar item, its tooltip and whether it keeps its title.
    ///
    /// - Parameters:
    ///   - item: the bar item to draw, a press button or a spacer.
    ///   - help: the tooltip and the accessible name of the button, "" for a spacer.
    ///   - keepsTitle: true when the app keeps the title of the button on the bar when labels are off or the view
    ///     is compact, which only a button that types a word does.
    public init(item: BarItem, help: String, keepsTitle: Bool = false) {
        self.item = item
        self.help = help
        self.keepsTitle = keepsTitle
    }
}

/// The buttons of one app: the preset the bar shows while this app is the app in front, found by `bundleID`.
public struct AppPreset: Equatable, Sendable {
    /// The bundle id of the app the preset belongs to. `AppPresets.preset(for:)` matches it exactly.
    public let bundleID: String
    /// The short name of the app: "Chrome", "Safari", "Herdr" or "Rex".
    public let name: String
    /// The entries of the bar, the buttons and the spacers between them, in the order the bar shows them.
    public let buttons: [AppPresetButton]

    /// Creates one preset from the app it belongs to and its entries.
    ///
    /// - Parameters:
    ///   - bundleID: the bundle id of the app the bar shows this preset for.
    ///   - name: the short name of the app, as the app names itself.
    ///   - buttons: the entries of the bar, buttons and spacers, in bar order.
    public init(bundleID: String, name: String, buttons: [AppPresetButton]) {
        self.bundleID = bundleID
        self.name = name
        self.buttons = buttons
    }

    /// The item of every entry in bar order, the spacers included, which is what the bar builds from.
    public var items: [BarItem] {
        buttons.map(\.item)
    }

    /// The tooltip of every button by the id of its item. A spacer has no tooltip and is left out.
    public var help: [String: String] {
        var tooltips: [String: String] = [:]
        for entry in buttons where entry.help.isEmpty == false {
            tooltips[entry.item.id] = entry.help
        }
        return tooltips
    }

    /// The ids of the buttons that keep their title, which are the buttons that type a word.
    public var keptTitles: Set<String> {
        Set(buttons.filter { $0.keepsTitle }.map(\.item.id))
    }
}

/// The four built-in app presets: the buttons the bar shows for Chrome, Safari, Herdr and Rex. Pure data, in
/// the order of `all`. The app picks the preset of the bundle id of the app in front with `preset(for:)` and
/// draws its `buttons`; nothing here posts a key, types a word or reads a window.
public enum AppPresets {
    /// Every preset, in this order: Chrome, Safari, Herdr, Rex.
    public static let all: [AppPreset] = [chrome, safari, herdr, rex]

    /// The preset of the app with `bundleID`, or nil when no preset belongs to that app. The match is exact:
    /// nil, "" and any other case or spelling hold no preset.
    ///
    /// - Parameter bundleID: the bundle id of the app in front, or nil when there is no app in front.
    /// - Returns: the preset of that app, or nil.
    public static func preset(for bundleID: String?) -> AppPreset? {
        guard let bundleID, !bundleID.isEmpty else {
            return nil
        }
        return all.first { $0.bundleID == bundleID }
    }

    /// The preset that holds the button with the item id `id`, or nil when no preset holds a button of that id. The
    /// match is exact. A spacer never matches, because a spacer is not a button.
    ///
    /// - Parameter id: the item id of the button, such as "app.herdr.split-right".
    /// - Returns: the preset that holds the button, or nil.
    public static func preset(holdingButton id: String) -> AppPreset? {
        all.first { preset in preset.buttons.contains { isButton($0, id: id) } }
    }

    /// The entry of the button with the item id `id`, or nil when no preset holds a button of that id (see
    /// `preset(holdingButton:)`).
    ///
    /// - Parameter id: the item id of the button, such as "app.herdr.split-right".
    /// - Returns: the entry the bar draws for that button, or nil.
    public static func button(id: String) -> AppPresetButton? {
        preset(holdingButton: id)?.buttons.first { isButton($0, id: id) }
    }

    /// True when `entry` is a button, not a spacer, and its item has the id `id`.
    private static func isButton(_ entry: AppPresetButton, id: String) -> Bool {
        guard entry.item.id == id, case .button = entry.item.kind else {
            return false
        }
        return true
    }

    /// One press button: an item of `units` grid units, named `title` with `symbol`, that presses `keyCode`
    /// with `modifiers`. Its id is `app.<app>.<slug>`.
    private static func button(
        app: String, slug: String, title: String, symbol: String, units: Int, keyCode: UInt16,
        modifiers: Set<KeyModifier>, help: String
    ) -> AppPresetButton {
        let item = BarItem(
            id: "app.\(app).\(slug)", kind: .button(.keystroke(keyCode: keyCode, modifiers: modifiers)),
            title: title, symbol: symbol, width: .fixed(WidthUnits.width(units: units)))
        return AppPresetButton(item: item, help: help)
    }

    /// One typing button: an item of `units` grid units, named `title` with `symbol`, that types `text` and
    /// never presses Return. Its id is `app.<app>.<slug>`, and it keeps its title when labels are off or the view
    /// is compact.
    private static func typing(
        app: String, slug: String, title: String, symbol: String, units: Int, text: String
    ) -> AppPresetButton {
        let item = BarItem(
            id: "app.\(app).\(slug)", kind: .button(.typeText(text)), title: title, symbol: symbol,
            width: .fixed(WidthUnits.width(units: units)))
        return AppPresetButton(
            item: item, help: "Types \u{201C}\(text)\u{201D} without pressing Return", keepsTitle: true)
    }

    /// One spacer: a gap of one grid unit, with no title, no symbol and no tooltip. Its id is
    /// `app.<app>.gap<number>`, and the numbers count the gaps of one app in bar order.
    private static func gap(app: String, number: Int) -> AppPresetButton {
        AppPresetButton(item: BarItem(id: "app.\(app).gap\(number)", kind: .spacer), help: "")
    }

    /// Chrome: twelve buttons and four gaps, in the order the bar shows them.
    private static let chrome = AppPreset(
        bundleID: "com.google.Chrome", name: "Chrome", buttons: chromeButtons)

    /// The sixteen entries of Chrome, in bar order: back and forward, a gap, the tabs, a gap, the page,
    /// a gap, the library, a gap, and the new window last. Back and forward are two units wide and draw
    /// their arrow alone, so no word of theirs is cut; their help names them.
    private static let chromeButtons: [AppPresetButton] = [
        button(
            app: "chrome", slug: "back", title: "", symbol: "chevron.backward", units: 2,
            keyCode: 33, modifiers: [.command], help: "Go back"),
        button(
            app: "chrome", slug: "forward", title: "", symbol: "chevron.forward", units: 2,
            keyCode: 30, modifiers: [.command], help: "Go forward"),
        gap(app: "chrome", number: 1),
        button(
            app: "chrome", slug: "prev-tab", title: "Prev Tab", symbol: "arrow.left.to.line", units: 5,
            keyCode: 123, modifiers: [.command, .option], help: "Previous tab"),
        button(
            app: "chrome", slug: "next-tab", title: "Next Tab", symbol: "arrow.right.to.line", units: 5,
            keyCode: 124, modifiers: [.command, .option], help: "Next tab"),
        button(
            app: "chrome", slug: "new-tab", title: "New Tab", symbol: "plus", units: 5, keyCode: 17,
            modifiers: [.command], help: "New tab"),
        button(
            app: "chrome", slug: "find-tab", title: "Find Tab", symbol: "magnifyingglass", units: 5,
            keyCode: 0, modifiers: [.command, .shift], help: "Search tabs"),
        gap(app: "chrome", number: 2),
        button(
            app: "chrome", slug: "address", title: "Address", symbol: "link", units: 4, keyCode: 37,
            modifiers: [.command], help: "Go to the address bar"),
        button(
            app: "chrome", slug: "reload", title: "Reload", symbol: "arrow.clockwise", units: 4, keyCode: 15,
            modifiers: [.command], help: "Reload this page"),
        gap(app: "chrome", number: 3),
        button(
            app: "chrome", slug: "bookmark", title: "Bookmark", symbol: "star", units: 5, keyCode: 2,
            modifiers: [.command], help: "Bookmark this page"),
        button(
            app: "chrome", slug: "bookmarks", title: "Bookmarks", symbol: "book", units: 5, keyCode: 11,
            modifiers: [.command, .option], help: "Show all bookmarks"),
        button(
            app: "chrome", slug: "history", title: "History", symbol: "clock.arrow.circlepath", units: 4,
            keyCode: 16, modifiers: [.command], help: "Show history"),
        gap(app: "chrome", number: 4),
        button(
            app: "chrome", slug: "new-window", title: "New Window", symbol: "macwindow.badge.plus", units: 6,
            keyCode: 45, modifiers: [.command], help: "New window")
    ]

    /// Safari: eleven buttons and four gaps, Chrome's set and order without Find Tab, and Safari's own keys.
    private static let safari = AppPreset(
        bundleID: "com.apple.Safari", name: "Safari", buttons: safariButtons)

    /// The fifteen entries of Safari, in bar order: back and forward, a gap, the tabs, a gap, the page,
    /// a gap, the library, a gap, and the new window last. Back and forward are two units wide and draw
    /// their arrow alone, so no word of theirs is cut; their help names them.
    private static let safariButtons: [AppPresetButton] = [
        button(
            app: "safari", slug: "back", title: "", symbol: "chevron.backward", units: 2,
            keyCode: 33, modifiers: [.command], help: "Go back"),
        button(
            app: "safari", slug: "forward", title: "", symbol: "chevron.forward", units: 2,
            keyCode: 30, modifiers: [.command], help: "Go forward"),
        gap(app: "safari", number: 1),
        button(
            app: "safari", slug: "prev-tab", title: "Prev Tab", symbol: "arrow.left.to.line", units: 5,
            keyCode: 48, modifiers: [.control, .shift], help: "Previous tab"),
        button(
            app: "safari", slug: "next-tab", title: "Next Tab", symbol: "arrow.right.to.line", units: 5,
            keyCode: 48, modifiers: [.control], help: "Next tab"),
        button(
            app: "safari", slug: "new-tab", title: "New Tab", symbol: "plus", units: 5, keyCode: 17,
            modifiers: [.command], help: "New tab"),
        gap(app: "safari", number: 2),
        button(
            app: "safari", slug: "address", title: "Address", symbol: "link", units: 4, keyCode: 37,
            modifiers: [.command], help: "Go to the address bar"),
        button(
            app: "safari", slug: "reload", title: "Reload", symbol: "arrow.clockwise", units: 4, keyCode: 15,
            modifiers: [.command], help: "Reload this page"),
        gap(app: "safari", number: 3),
        button(
            app: "safari", slug: "bookmark", title: "Bookmark", symbol: "star", units: 5, keyCode: 2,
            modifiers: [.command], help: "Bookmark this page"),
        button(
            app: "safari", slug: "bookmarks", title: "Bookmarks", symbol: "book", units: 5, keyCode: 11,
            modifiers: [.command, .option], help: "Edit bookmarks"),
        button(
            app: "safari", slug: "history", title: "History", symbol: "clock.arrow.circlepath", units: 4,
            keyCode: 16, modifiers: [.command], help: "Show history"),
        gap(app: "safari", number: 4),
        button(
            app: "safari", slug: "new-window", title: "New Window", symbol: "macwindow.badge.plus", units: 6,
            keyCode: 45, modifiers: [.command], help: "New window")
    ]

    /// Herdr: eight buttons and two gaps, the last three of which type a word.
    private static let herdr = AppPreset(bundleID: "dev.herdr.app", name: "Herdr", buttons: herdrButtons)

    /// The ten entries of Herdr, in bar order: the views, the gap, the splits, the gap, and the three words.
    private static let herdrButtons: [AppPresetButton] = [
        button(
            app: "herdr", slug: "agents", title: "Agents", symbol: "sparkles", units: 4, keyCode: 30,
            modifiers: [.command], help: "Next agent"),
        button(
            app: "herdr", slug: "tabs", title: "Tabs", symbol: "square.on.square", units: 3, keyCode: 48,
            modifiers: [.control], help: "Next tab"),
        button(
            app: "herdr", slug: "sidebar", title: "Sidebar", symbol: "sidebar.left", units: 4, keyCode: 11,
            modifiers: [.command], help: "Show or hide the sidebar"),
        gap(app: "herdr", number: 1),
        button(
            app: "herdr", slug: "split-right", title: "Split Right", symbol: "rectangle.split.2x1", units: 5,
            keyCode: 2, modifiers: [.command], help: "Split side by side"),
        button(
            app: "herdr", slug: "split-down", title: "Split Down", symbol: "rectangle.split.1x2", units: 5,
            keyCode: 2, modifiers: [.command, .shift], help: "Split top and bottom"),
        gap(app: "herdr", number: 2),
        typing(
            app: "herdr", slug: "approve", title: "Approve", symbol: "checkmark", units: 4,
            text: "Approve"),
        typing(
            app: "herdr", slug: "disapprove", title: "Disapprove", symbol: "xmark", units: 5,
            text: "Disapprove"),
        typing(
            app: "herdr", slug: "elaborate", title: "Elaborate", symbol: "text.bubble", units: 5,
            text: "Elaborate")
    ]

    /// Rex: eight buttons and two gaps, with Herdr's words and keys of its own.
    private static let rex = AppPreset(bundleID: "com.superlogical.rex", name: "Rex", buttons: rexButtons)

    /// The ten entries of Rex, in bar order: the views, the gap, the splits, the gap, and the three words.
    private static let rexButtons: [AppPresetButton] = [
        button(
            app: "rex", slug: "tabs", title: "Tabs", symbol: "square.on.square", units: 3, keyCode: 48,
            modifiers: [.control], help: "Next tab"),
        button(
            app: "rex", slug: "sessions", title: "Sessions", symbol: "rectangle.3.group", units: 4,
            keyCode: 40, modifiers: [.command], help: "Change session"),
        button(
            app: "rex", slug: "side-menu", title: "Side Menu", symbol: "sidebar.left", units: 4,
            keyCode: 44, modifiers: [.command], help: "Open or close the side menu"),
        gap(app: "rex", number: 1),
        button(
            app: "rex", slug: "split-left", title: "Split Left", symbol: "rectangle.split.2x1", units: 5,
            keyCode: 123, modifiers: [.command, .shift], help: "Split side by side"),
        button(
            app: "rex", slug: "split-down", title: "Split Down", symbol: "rectangle.split.1x2", units: 5,
            keyCode: 2, modifiers: [.command, .shift], help: "Split top and bottom"),
        gap(app: "rex", number: 2),
        typing(
            app: "rex", slug: "approve", title: "Approve", symbol: "checkmark", units: 4,
            text: "Approve"),
        typing(
            app: "rex", slug: "disapprove", title: "Disapprove", symbol: "xmark", units: 5,
            text: "Disapprove"),
        typing(
            app: "rex", slug: "elaborate", title: "Elaborate", symbol: "text.bubble", units: 5,
            text: "Elaborate")
    ]
}
