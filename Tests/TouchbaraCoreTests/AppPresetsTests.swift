import Testing

@testable import TouchbaraCore

/// What a table row says a button does when it is pressed: a key with its modifiers, a typed word, or a gap.
private enum PresetRowAction: Equatable, Sendable {
    case key(keyCode: UInt16, modifiers: Set<KeyModifier>)
    case typed(String)
    case gap
}

/// One expected row of a preset table. The rows are typed out by hand and never read back from the code, so
/// a test compares the shipped preset with them instead of comparing the code with itself.
private struct PresetRow: Equatable, Sendable {
    let id: String
    let title: String
    let symbol: String?
    /// The width of the entry in grid units, the unit `WidthUnits` names.
    let units: Int
    let action: PresetRowAction
    let help: String

    /// True when the row's button keeps its title, which only a button that types a word does.
    var keepsTitle: Bool {
        switch action {
        case .typed:
            return true
        case .key, .gap:
            return false
        }
    }
}

/// The four built-in app presets: pure data in Core, the buttons the app shows when Chrome, Safari, Herdr or Rex
/// is in front. Nothing here presses a key, types a word or reads a window.
@Suite("The built-in app presets")
struct AppPresetsTests {
    /// The four bundle ids, in the order of `AppPresets.all`.
    private static let bundleIDs = [
        "com.google.Chrome", "com.apple.Safari", "dev.herdr.app", "com.superlogical.rex"
    ]

    /// The Chrome table: twelve buttons and four gaps, in the order the bar shows them.
    private static let chromeTable: [PresetRow] = [
        PresetRow(
            id: "app.chrome.back", title: "", symbol: "chevron.backward", units: 2,
            action: .key(keyCode: 33, modifiers: [.command]), help: "Go back"),
        PresetRow(
            id: "app.chrome.forward", title: "", symbol: "chevron.forward", units: 2,
            action: .key(keyCode: 30, modifiers: [.command]), help: "Go forward"),
        PresetRow(id: "app.chrome.gap1", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.chrome.prev-tab", title: "Prev Tab", symbol: "arrow.left.to.line", units: 5,
            action: .key(keyCode: 123, modifiers: [.command, .option]), help: "Previous tab"),
        PresetRow(
            id: "app.chrome.next-tab", title: "Next Tab", symbol: "arrow.right.to.line", units: 5,
            action: .key(keyCode: 124, modifiers: [.command, .option]), help: "Next tab"),
        PresetRow(
            id: "app.chrome.new-tab", title: "New Tab", symbol: "plus", units: 5,
            action: .key(keyCode: 17, modifiers: [.command]), help: "New tab"),
        PresetRow(
            id: "app.chrome.find-tab", title: "Find Tab", symbol: "magnifyingglass", units: 5,
            action: .key(keyCode: 0, modifiers: [.command, .shift]), help: "Search tabs"),
        PresetRow(id: "app.chrome.gap2", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.chrome.address", title: "Address", symbol: "link", units: 4,
            action: .key(keyCode: 37, modifiers: [.command]), help: "Go to the address bar"),
        PresetRow(
            id: "app.chrome.reload", title: "Reload", symbol: "arrow.clockwise", units: 4,
            action: .key(keyCode: 15, modifiers: [.command]), help: "Reload this page"),
        PresetRow(id: "app.chrome.gap3", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.chrome.bookmark", title: "Bookmark", symbol: "star", units: 5,
            action: .key(keyCode: 2, modifiers: [.command]), help: "Bookmark this page"),
        PresetRow(
            id: "app.chrome.bookmarks", title: "Bookmarks", symbol: "book", units: 5,
            action: .key(keyCode: 11, modifiers: [.command, .option]), help: "Show all bookmarks"),
        PresetRow(
            id: "app.chrome.history", title: "History", symbol: "clock.arrow.circlepath", units: 4,
            action: .key(keyCode: 16, modifiers: [.command]), help: "Show history"),
        PresetRow(id: "app.chrome.gap4", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.chrome.new-window", title: "New Window", symbol: "macwindow.badge.plus", units: 6,
            action: .key(keyCode: 45, modifiers: [.command]), help: "New window")
    ]

    /// The Safari table: Chrome's set and order without "Find Tab", so the second gap follows "New Tab".
    private static let safariTable: [PresetRow] = [
        PresetRow(
            id: "app.safari.back", title: "", symbol: "chevron.backward", units: 2,
            action: .key(keyCode: 33, modifiers: [.command]), help: "Go back"),
        PresetRow(
            id: "app.safari.forward", title: "", symbol: "chevron.forward", units: 2,
            action: .key(keyCode: 30, modifiers: [.command]), help: "Go forward"),
        PresetRow(id: "app.safari.gap1", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.safari.prev-tab", title: "Prev Tab", symbol: "arrow.left.to.line", units: 5,
            action: .key(keyCode: 48, modifiers: [.control, .shift]), help: "Previous tab"),
        PresetRow(
            id: "app.safari.next-tab", title: "Next Tab", symbol: "arrow.right.to.line", units: 5,
            action: .key(keyCode: 48, modifiers: [.control]), help: "Next tab"),
        PresetRow(
            id: "app.safari.new-tab", title: "New Tab", symbol: "plus", units: 5,
            action: .key(keyCode: 17, modifiers: [.command]), help: "New tab"),
        PresetRow(id: "app.safari.gap2", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.safari.address", title: "Address", symbol: "link", units: 4,
            action: .key(keyCode: 37, modifiers: [.command]), help: "Go to the address bar"),
        PresetRow(
            id: "app.safari.reload", title: "Reload", symbol: "arrow.clockwise", units: 4,
            action: .key(keyCode: 15, modifiers: [.command]), help: "Reload this page"),
        PresetRow(id: "app.safari.gap3", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.safari.bookmark", title: "Bookmark", symbol: "star", units: 5,
            action: .key(keyCode: 2, modifiers: [.command]), help: "Bookmark this page"),
        PresetRow(
            id: "app.safari.bookmarks", title: "Bookmarks", symbol: "book", units: 5,
            action: .key(keyCode: 11, modifiers: [.command, .option]), help: "Edit bookmarks"),
        PresetRow(
            id: "app.safari.history", title: "History", symbol: "clock.arrow.circlepath", units: 4,
            action: .key(keyCode: 16, modifiers: [.command]), help: "Show history"),
        PresetRow(id: "app.safari.gap4", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.safari.new-window", title: "New Window", symbol: "macwindow.badge.plus", units: 6,
            action: .key(keyCode: 45, modifiers: [.command]), help: "New window")
    ]

    /// The Herdr table: eight buttons and two gaps, the last three of which type a word.
    private static let herdrTable: [PresetRow] = [
        PresetRow(
            id: "app.herdr.agents", title: "Agents", symbol: "sparkles", units: 4,
            action: .key(keyCode: 30, modifiers: [.command]), help: "Next agent"),
        PresetRow(
            id: "app.herdr.tabs", title: "Tabs", symbol: "square.on.square", units: 3,
            action: .key(keyCode: 48, modifiers: [.control]), help: "Next tab"),
        PresetRow(
            id: "app.herdr.sidebar", title: "Sidebar", symbol: "sidebar.left", units: 4,
            action: .key(keyCode: 11, modifiers: [.command]), help: "Show or hide the sidebar"),
        PresetRow(id: "app.herdr.gap1", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.herdr.split-right", title: "Split Right", symbol: "rectangle.split.2x1", units: 5,
            action: .key(keyCode: 2, modifiers: [.command]), help: "Split side by side"),
        PresetRow(
            id: "app.herdr.split-down", title: "Split Down", symbol: "rectangle.split.1x2", units: 5,
            action: .key(keyCode: 2, modifiers: [.command, .shift]), help: "Split top and bottom"),
        PresetRow(id: "app.herdr.gap2", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.herdr.approve", title: "Approve", symbol: "checkmark", units: 4,
            action: .typed("Approve"), help: "Types \u{201C}Approve\u{201D} without pressing Return"),
        PresetRow(
            id: "app.herdr.disapprove", title: "Disapprove", symbol: "xmark", units: 5,
            action: .typed("Disapprove"), help: "Types \u{201C}Disapprove\u{201D} without pressing Return"),
        PresetRow(
            id: "app.herdr.elaborate", title: "Elaborate", symbol: "text.bubble", units: 5,
            action: .typed("Elaborate"), help: "Types \u{201C}Elaborate\u{201D} without pressing Return")
    ]

    /// The Rex table: eight buttons and two gaps, with Herdr's word buttons and keys of its own.
    private static let rexTable: [PresetRow] = [
        PresetRow(
            id: "app.rex.tabs", title: "Tabs", symbol: "square.on.square", units: 3,
            action: .key(keyCode: 48, modifiers: [.control]), help: "Next tab"),
        PresetRow(
            id: "app.rex.sessions", title: "Sessions", symbol: "rectangle.3.group", units: 4,
            action: .key(keyCode: 40, modifiers: [.command]), help: "Change session"),
        PresetRow(
            id: "app.rex.side-menu", title: "Side Menu", symbol: "sidebar.left", units: 4,
            action: .key(keyCode: 44, modifiers: [.command]), help: "Open or close the side menu"),
        PresetRow(id: "app.rex.gap1", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.rex.split-left", title: "Split Left", symbol: "rectangle.split.2x1", units: 5,
            action: .key(keyCode: 123, modifiers: [.command, .shift]), help: "Split side by side"),
        PresetRow(
            id: "app.rex.split-down", title: "Split Down", symbol: "rectangle.split.1x2", units: 5,
            action: .key(keyCode: 2, modifiers: [.command, .shift]), help: "Split top and bottom"),
        PresetRow(id: "app.rex.gap2", title: "", symbol: nil, units: 1, action: .gap, help: ""),
        PresetRow(
            id: "app.rex.approve", title: "Approve", symbol: "checkmark", units: 4,
            action: .typed("Approve"), help: "Types \u{201C}Approve\u{201D} without pressing Return"),
        PresetRow(
            id: "app.rex.disapprove", title: "Disapprove", symbol: "xmark", units: 5,
            action: .typed("Disapprove"), help: "Types \u{201C}Disapprove\u{201D} without pressing Return"),
        PresetRow(
            id: "app.rex.elaborate", title: "Elaborate", symbol: "text.bubble", units: 5,
            action: .typed("Elaborate"), help: "Types \u{201C}Elaborate\u{201D} without pressing Return")
    ]

    /// The preset of `AppPresets.all` whose name is `name`, or nil when no preset has that name.
    private static func preset(named name: String) -> AppPreset? {
        AppPresets.all.first(where: { $0.name == name })
    }

    /// The entries of `preset` that are not spacers, that is the buttons a press acts on.
    private static func realButtons(of preset: AppPreset) -> [AppPresetButton] {
        preset.buttons.filter { $0.item.kind != .spacer }
    }

    /// The text `entry` types when its action types text, and nil for every other action.
    private static func typedText(of entry: AppPresetButton) -> String? {
        if case .button(.typeText(let text, _)) = entry.item.kind {
            return text
        }
        return nil
    }

    /// The modifiers of the key `entry` presses, and nil when its action presses no key at all.
    private static func keyModifiers(of entry: AppPresetButton) -> Set<KeyModifier>? {
        if case .button(.keystroke(_, let modifiers)) = entry.item.kind {
            return modifiers
        }
        return nil
    }

    /// The ids of the entries of `preset` whose action types text.
    private static func typedIDs(of preset: AppPreset) -> Set<String> {
        var ids: Set<String> = []
        for entry in preset.buttons where typedText(of: entry) != nil {
            ids.insert(entry.item.id)
        }
        return ids
    }

    /// The `ItemKind` a table row asks for: a spacer for a gap row, and a key or a typed word button otherwise.
    private static func expectedKind(of row: PresetRow) -> ItemKind {
        switch row.action {
        case .gap:
            return .spacer
        case .key(let keyCode, let modifiers):
            return .button(.keystroke(keyCode: keyCode, modifiers: modifiers))
        case .typed(let text):
            return .button(.typeText(text))
        }
    }

    /// Compares one entry of a preset with one row of the expected table: the id, whether it is a spacer or a
    /// button and which action it holds, the title, the symbol, the width, the tooltip and the kept title. Each
    /// expectation names the entry, so a wrong row is found by its own id instead of by its place.
    private static func expectEntry(_ entry: AppPresetButton, row: PresetRow) {
        let item = entry.item
        #expect(item.id == row.id, "the id of \(row.id)")
        #expect(item.kind == expectedKind(of: row), "the kind and the action of \(row.id)")
        #expect(item.title == row.title, "the title of \(row.id)")
        #expect(item.symbol == row.symbol, "the symbol of \(row.id)")
        #expect(item.width == .fixed(WidthUnits.width(units: row.units)), "the width of \(row.id)")
        #expect(entry.help == row.help, "the tooltip of \(row.id)")
        #expect(entry.keepsTitle == row.keepsTitle, "the kept title of \(row.id)")
    }

    /// Compares every entry of `preset` with `table`, in order, after checking how many entries there are.
    private static func expectEntries(of preset: AppPreset, table: [PresetRow]) {
        #expect(preset.buttons.count == table.count, "the number of entries of \(preset.name)")
        for index in table.indices {
            guard index < preset.buttons.count else { return }
            expectEntry(preset.buttons[index], row: table[index])
        }
    }

    /// Input: the preset named Chrome, which the test also checks by its bundle id and its name. Expected:
    /// sixteen entries in the order of `chromeTable`, twelve buttons and four gaps. Why: the app shows this set
    /// when Chrome is in front, so every entry has to be the exact button, key, width and tooltip.
    @Test("the Chrome preset is the sixteen rows of the Chrome table, in that order")
    func chromePresetIsItsTable() throws {
        let preset = try #require(Self.preset(named: "Chrome"), "the four presets hold Chrome")
        #expect(preset.bundleID == "com.google.Chrome", "the bundle id of Chrome's preset")
        #expect(preset.name == "Chrome", "the name of Chrome's preset")
        Self.expectEntries(of: preset, table: Self.chromeTable)
    }

    /// Input: the preset named Safari, which the test also checks by its bundle id and its name. Expected:
    /// fifteen entries in the order of `safariTable`: Chrome's set without "Find Tab", and Safari's own keys for
    /// the tabs and for the bookmarks. Why: Safari has no tab search, so a Chrome row would mislead the user.
    @Test("the Safari preset is the fifteen rows of the Safari table, in that order")
    func safariPresetIsItsTable() throws {
        let preset = try #require(Self.preset(named: "Safari"), "the four presets hold Safari")
        #expect(preset.bundleID == "com.apple.Safari", "the bundle id of Safari's preset")
        #expect(preset.name == "Safari", "the name of Safari's preset")
        Self.expectEntries(of: preset, table: Self.safariTable)
    }

    /// Input: the Back and Forward entries of Chrome and of Safari. Expected: each has an empty title, its arrow, two
    /// grid units (38 points), no kept title, and the tooltip that names it. Why: two units cannot hold a word beside
    /// the arrow, so a title would show only as a cut stub, and the tooltip is the name the button reads.
    @Test("the Back and Forward buttons draw their arrow alone, two units wide, and their tooltip names them")
    func navigationButtonsDrawTheirArrowAlone() throws {
        let navigation: [(id: String, symbol: String, help: String)] = [
            ("app.chrome.back", "chevron.backward", "Go back"),
            ("app.chrome.forward", "chevron.forward", "Go forward"),
            ("app.safari.back", "chevron.backward", "Go back"),
            ("app.safari.forward", "chevron.forward", "Go forward")
        ]
        let entries = AppPresets.all.flatMap(\.buttons)
        for row in navigation {
            let entry = try #require(entries.first { $0.item.id == row.id }, "the entry \(row.id) exists")
            #expect(entry.item.title.isEmpty, "the title of \(row.id) is empty, so no word is cut")
            #expect(entry.item.symbol == row.symbol, "the arrow of \(row.id)")
            #expect(entry.item.width == .fixed(WidthUnits.width(units: 2)), "the width of \(row.id)")
            #expect(entry.help == row.help, "the tooltip of \(row.id) names it")
            #expect(entry.keepsTitle == false, "\(row.id) keeps no title")
        }
    }

    /// Input: the preset named Herdr, which the test also checks by its bundle id and its name. Expected: ten
    /// entries in the order of `herdrTable`, the last three of which type a word instead of pressing a key.
    /// Why: Herdr's buttons use its documented default keys, and the three words are typed, not pressed.
    @Test("the Herdr preset is the ten rows of the Herdr table, in that order")
    func herdrPresetIsItsTable() throws {
        let preset = try #require(Self.preset(named: "Herdr"), "the four presets hold Herdr")
        #expect(preset.bundleID == "dev.herdr.app", "the bundle id of Herdr's preset")
        #expect(preset.name == "Herdr", "the name of Herdr's preset")
        Self.expectEntries(of: preset, table: Self.herdrTable)
    }

    /// Input: the preset named Rex, which the test also checks by its bundle id and its name. Expected: ten
    /// entries in the order of `rexTable`, with its own session key and its own split key. Why: Rex keeps Herdr's
    /// word buttons but reaches the same views with keys of its own, so its table is not Herdr's table.
    @Test("the Rex preset is the ten rows of the Rex table, in that order")
    func rexPresetIsItsTable() throws {
        let preset = try #require(Self.preset(named: "Rex"), "the four presets hold Rex")
        #expect(preset.bundleID == "com.superlogical.rex", "the bundle id of Rex's preset")
        #expect(preset.name == "Rex", "the name of Rex's preset")
        Self.expectEntries(of: preset, table: Self.rexTable)
    }

    /// Input: the four presets. Expected: 16, 15, 10 and 10 entries in all, and 12, 11, 8 and 8 of them buttons.
    /// Why: a preset holds its gaps as well as its buttons, so the two counts differ by the number of gaps, and
    /// a dropped or a duplicated row shows up in one of the two counts.
    @Test("the presets hold 12, 11, 8 and 8 buttons out of 16, 15, 10 and 10 entries")
    func entryAndButtonCounts() {
        #expect(AppPresets.all.map(\.buttons.count) == [16, 15, 10, 10], "the entries of each preset")
        #expect(
            AppPresets.all.map { Self.realButtons(of: $0).count } == [12, 11, 8, 8], "the buttons per preset"
        )
    }

    /// Input: `AppPresets.all`. Expected: four presets named Chrome, Safari, Herdr and Rex in that order, each
    /// with its own bundle id. Why: the app shows the preset of the app in front, so each preset has to name one
    /// app exactly, and two presets with one bundle id could never both be reached.
    @Test("all holds Chrome, Safari, Herdr and Rex in that order, each with its own bundle id")
    func allHoldsFourPresetsInOrder() {
        #expect(AppPresets.all.map(\.name) == ["Chrome", "Safari", "Herdr", "Rex"], "the names in order")
        #expect(AppPresets.all.map(\.bundleID) == Self.bundleIDs, "the bundle ids in order")
        #expect(
            Set(AppPresets.all.map(\.bundleID)).count == AppPresets.all.count, "four different bundle ids"
        )
    }

    /// Input: the items of every preset. Expected: no item id occurs twice inside one preset, and no item id
    /// occurs twice across the four presets. Why: the app keys the buttons it builds by id, so a second item with
    /// the same id would take the place of the first one and one button of the view would be lost.
    @Test("every item id occurs once inside a preset and once across the four presets")
    func itemIDsAreUnique() {
        let everyID = AppPresets.all.flatMap { $0.items.map(\.id) }
        #expect(Set(everyID).count == everyID.count, "no item id occurs twice across the presets")
        for preset in AppPresets.all {
            #expect(
                Set(preset.items.map(\.id)).count == preset.items.count, "no duplicate id in \(preset.name)"
            )
        }
    }

    /// Input: every entry of every preset whose kind is a spacer. Expected: an empty title, no symbol, an empty
    /// tooltip, no kept title, and the width of one grid unit. Why: a spacer only separates clusters of buttons,
    /// so it holds no content, says nothing in a tooltip and keeps no label of its own.
    @Test("a spacer is a gap with no title, no symbol, no tooltip and the width of one grid unit")
    func spacersArePlainGaps() {
        for preset in AppPresets.all {
            for entry in preset.buttons where entry.item.kind == .spacer {
                #expect(entry.item.title.isEmpty, "the title of the spacer \(entry.item.id)")
                #expect(entry.item.symbol == nil, "the symbol of the spacer \(entry.item.id)")
                #expect(entry.help.isEmpty, "the tooltip of the spacer \(entry.item.id)")
                #expect(entry.keepsTitle == false, "the spacer \(entry.item.id) keeps no title")
                #expect(
                    entry.item.width == .fixed(WidthUnits.width(units: 1)),
                    "the spacer \(entry.item.id) is one grid unit wide"
                )
            }
        }
    }

    /// Input: every entry of every preset whose action types text. Expected: the typed text equals the title of
    /// the button, holds no newline and no carriage return, and passes `BarAction.typeTextProblem`. Why: a typing
    /// action sends characters only and never presses Return, so a line break would break the rule the decoder
    /// keeps and an empty text would type nothing at all.
    @Test("a typing button types its own word, holds no line break, and passes the typeText rule")
    func typingButtonsTypeTheirOwnWord() {
        for preset in AppPresets.all {
            for entry in preset.buttons {
                guard let text = Self.typedText(of: entry) else { continue }
                let id = entry.item.id
                #expect(text == entry.item.title, "the typed word of \(id) is the title")
                #expect(text.contains("\n") == false, "typed text of \(id) holds no newline")
                #expect(text.contains("\r") == false, "typed text of \(id) holds no carriage return")
                #expect(BarAction.typeTextProblem(text) == nil, "typed text of \(id) can be typed")
            }
        }
    }

    /// Input: every entry of every preset. Expected: a button keeps its title exactly when it types text. Why:
    /// the word buttons are the exception to labels off and compact views, so they keep their words on the bar,
    /// while a key button shows only its symbol there; a key button that kept its title would lose its
    /// symbol-only look, and a word button that did not would lose its word.
    @Test("only the buttons that type a word keep their title")
    func onlyTypingButtonsKeepTitle() {
        for preset in AppPresets.all {
            for entry in preset.buttons {
                let id = entry.item.id
                #expect(entry.keepsTitle == (Self.typedText(of: entry) != nil), "keepsTitle of \(id)")
            }
        }
    }

    /// Input: the four presets. Expected: `keptTitles` holds the three ids of the word buttons of Herdr and of
    /// Rex, nothing for Chrome and Safari, and for each preset exactly the ids of the buttons that type text.
    /// Why: `keptTitles` is the list the app uses to keep a word on the bar when labels are off or the view is
    /// compact, so it has to name the word buttons and no other button.
    @Test("keptTitles holds the word button ids of Herdr and Rex, and none for Chrome and Safari")
    func keptTitlesHoldTheWordButtonIDs() throws {
        let herdr = try #require(Self.preset(named: "Herdr"), "the four presets hold Herdr")
        let rex = try #require(Self.preset(named: "Rex"), "the four presets hold Rex")
        let herdrWords: Set<String> = ["app.herdr.approve", "app.herdr.disapprove", "app.herdr.elaborate"]
        let rexWords: Set<String> = ["app.rex.approve", "app.rex.disapprove", "app.rex.elaborate"]
        #expect(herdr.keptTitles == herdrWords, "Herdr keeps the titles of its three word buttons")
        #expect(rex.keptTitles == rexWords, "Rex keeps the titles of its three word buttons")
        #expect(herdr.keptTitles == Self.typedIDs(of: herdr), "keptTitles names the buttons of Herdr")
        #expect(rex.keptTitles == Self.typedIDs(of: rex), "keptTitles names the buttons of Rex")
        #expect(Self.preset(named: "Chrome")?.keptTitles.isEmpty == true, "Chrome keeps no title")
        #expect(Self.preset(named: "Safari")?.keptTitles.isEmpty == true, "Safari keeps no title")
    }

    /// Input: every preset. Expected: `items` lists the item of every button in order, the spacers included.
    /// Why: the app builds the bar from `items`, so a button left out of it would never be drawn, however well
    /// the buttons list holds it.
    @Test("items lists the item of every button in order, the spacers included")
    func itemsListEveryButton() {
        for preset in AppPresets.all {
            #expect(preset.items == preset.buttons.map(\.item), "the items of \(preset.name)")
        }
    }

    /// Input: every preset. Expected: one help entry per real button, no entry for a spacer, and a value that
    /// equals the tooltip of that button and is never empty. Why: the tooltip and the accessible name of a button
    /// come from this map, so a missing entry leaves a button without a name and an empty one says nothing.
    @Test("help holds one non empty tooltip per real button, and none for a spacer")
    func helpHoldsOneTooltipPerButton() {
        for preset in AppPresets.all {
            let real = Self.realButtons(of: preset)
            #expect(preset.help.count == real.count, "one help entry per button of \(preset.name)")
            for entry in real {
                #expect(preset.help[entry.item.id] == entry.help, "the tooltip of \(entry.item.id)")
                #expect(entry.help.isEmpty == false, "the tooltip of \(entry.item.id) is not empty")
            }
            let gaps = Set(preset.buttons.filter { $0.item.kind == .spacer }.map(\.item.id))
            #expect(gaps.isDisjoint(with: Set(preset.help.keys)), "no spacer tooltip in \(preset.name)")
        }
    }

    /// Input: the bundle id of each preset and the preset list itself. Expected: `preset(for:)` returns that very
    /// preset for its own bundle id. Why: the app looks the preset up by the bundle id of the app in front, so the
    /// lookup has to find every preset by the id the preset holds.
    @Test("preset(for:) finds each preset by its exact bundle id")
    func lookupFindsEachPreset() throws {
        for name in ["Chrome", "Safari", "Herdr", "Rex"] {
            let preset = try #require(Self.preset(named: name), "the four presets hold \(name)")
            #expect(AppPresets.preset(for: preset.bundleID) == preset, "the preset of \(preset.bundleID)")
        }
        #expect(AppPresets.preset(for: "com.google.Chrome")?.name == "Chrome", "Chrome by its bundle id")
        #expect(AppPresets.preset(for: "dev.herdr.app")?.name == "Herdr", "Herdr by its bundle id")
    }

    /// Input: no app, an empty id, the id of an app with no preset, and the Chrome id with the wrong case or with
    /// a space after it. Expected: nil each time. Why: the lookup is exact, so another case would show another
    /// app's buttons and a stray space would show nothing at all for a real app.
    @Test("preset(for:) returns nil for no app, an empty id, an unknown id and an id that is not exact")
    func lookupReturnsNilWithoutAnExactMatch() {
        #expect(AppPresets.preset(for: nil) == nil, "no app in front")
        #expect(AppPresets.preset(for: "") == nil, "an empty bundle id")
        #expect(AppPresets.preset(for: "com.example.Unknown") == nil, "an app that has no preset")
        #expect(AppPresets.preset(for: "com.google.chrome") == nil, "the Chrome id in lower case")
        #expect(AppPresets.preset(for: "COM.GOOGLE.CHROME") == nil, "the Chrome id in upper case")
        #expect(AppPresets.preset(for: "com.google.Chrome ") == nil, "the Chrome id with a space after it")
    }

    /// Input: every real button of every preset that is not a word button. Expected: its action is a keystroke
    /// and the keystroke holds at least one modifier. Why: a bare letter with no modifier would be typed into the
    /// app as text instead of pressing the key the button means.
    @Test("every button that is not a word button presses a key with at least one modifier")
    func otherButtonsPressAModifiedKey() {
        for preset in AppPresets.all {
            for entry in Self.realButtons(of: preset) where Self.typedText(of: entry) == nil {
                let press = Self.keyModifiers(of: entry)
                #expect(press != nil, "the button \(entry.item.id) presses a key")
                #expect(press?.isEmpty == false, "the button \(entry.item.id) holds a modifier")
            }
        }
    }
}
