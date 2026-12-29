import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The pure rules of an app's copy. The copy is an ordinary group that
/// carries the app's bundle id in `BarGroup.app`; its items are the items of the app's built-in view without
/// its More, its name, its symbol, its tiles and the rule that marks a placed preset button all follow from
/// its preset, and the bar draws it through the one `AppViewFit.row`, so a copy shows the same pixels as the
/// view.
///
/// Every width below is worked out from a real preset through `AppViewFit`, never typed in, so the tests
/// follow the fit instead of pinning its numbers: `wide` is the width the full row of a preset needs,
/// `compact` the width its compact row needs, and `tooNarrow` one point less than that, where the app view
/// cuts its row into pages. The one sweep test is the exception: it reads every whole width from 0 to 1400
/// instead of a width the fit works out, so the whole range is checked, not only the widths a row needs.

/// The bundle id of Chrome, the app whose copy the copy groups of these tests carry most often.
private let chromeBundleID = "com.google.Chrome"

/// The bundle id of Safari, the second built-in view.
private let safariBundleID = "com.apple.Safari"

/// The bundle id of Herdr, the app whose preset holds the buttons that type a word.
private let herdrBundleID = "dev.herdr.app"

/// The bundle id of an app no preset belongs to, the app a group may name and still be no copy of a view.
private let unknownBundleID = "com.example.none"

/// The three widths one preset is tested at, each of them the width a real row of that preset needs exactly.
private struct PresetWidths {
    /// The width the full row of the preset's items needs, which that row fits exactly.
    let wide: CGFloat
    /// The width the compact row needs, which that row fits exactly.
    let compact: CGFloat
    /// One point less than `compact`, where the compact row does not fit and the app view cuts into pages.
    let tooNarrow: CGFloat
}

/// The three widths of `preset`, all three worked out from its own items through `AppViewFit`.
///
/// - Parameter preset: the app preset whose widths these tests read.
/// - Returns: the width the full row needs, the width the compact row needs, and one point less than that.
private func widths(for preset: AppPreset) -> PresetWidths {
    let wide = AppViewFit.rowWidth(of: preset.items)
    let compact = AppViewFit.rowWidth(
        of: AppViewFit.row(of: preset.items, keptTitles: preset.keptTitles, width: 0).items)
    let tooNarrow = compact - 1
    #expect(compact < wide, "\(preset.name): the compact row is narrower than the full row")
    let paged = AppViewFit.fit(preset.items, keptTitles: preset.keptTitles, width: tooNarrow, page: 0)
    #expect(paged.pageCount > 1, "\(preset.name): the compact row does not fit at \(tooNarrow)")
    return PresetWidths(wide: wide, compact: compact, tooNarrow: tooNarrow)
}

/// The items the app's view shows at `width`, the More a paged view ends with taken out: what a copy of that
/// app holds at that width, and what the bar draws of it.
///
/// - Parameters:
///   - preset: the app whose built-in view is read.
///   - width: the width of the bar the view is read in.
/// - Returns: the items of the first page, in bar order, without the More.
private func appViewItems(of preset: AppPreset, width: CGFloat) -> [BarItem] {
    let shown = AppViewFit.fit(preset.items, keptTitles: preset.keptTitles, width: width, page: 0)
    return shown.items.filter { $0.id != AppViewFit.moreID }
}

/// One group these tests build: an id, a name, its items, and the app whose copy it is, nil for an ordinary
/// group.
///
/// - Parameters:
///   - id: the id of the group, which has to be a valid `GroupID`.
///   - name: the name of the group.
///   - items: the items the group holds, none by default.
///   - app: the bundle id the group carries under `app`, nil for no app at all.
/// - Returns: the group.
private func testGroup(id: String, name: String, items: [BarItem] = [], app: String? = nil) -> BarGroup {
    BarGroup(id: GroupID(id)!, name: name, items: items, app: app)
}

/// The copy of `preset`: a group named after the app, holding `items`, and carrying the app's bundle id in
/// `app`, the one mark that makes a group the copy of that app.
///
/// - Parameters:
///   - preset: the app the copy is of.
///   - items: the items the copy stores.
///   - id: the id of the group, the same for every copy unless a test needs two of them at once.
/// - Returns: the copy group.
private func copy(of preset: AppPreset, items: [BarItem], id: String = "chrome-copy") -> BarGroup {
    testGroup(id: id, name: preset.name, items: items, app: preset.bundleID)
}

/// A button of the user's own: a key button whose id no preset holds.
///
/// - Parameter id: the id of the item, "my-own" unless a test asks for another.
/// - Returns: the custom button.
private func customButton(id: String = "my-own") -> BarItem {
    BarItem(
        id: id, kind: .button(.keystroke(keyCode: 33, modifiers: [.command])), title: "Own",
        symbol: "square", width: .fixed(WidthUnits.width(units: 3)))
}

/// True when the item is a spacer, the one kind a copy never trims from its middle and never offers as a
/// tile.
///
/// - Parameter item: the item to read.
/// - Returns: true for a spacer, false for every other item.
private func isSpacer(_ item: BarItem) -> Bool {
    if case .spacer = item.kind {
        return true
    }
    return false
}

/// True when the item is an app command button, the one kind a copy never holds.
///
/// - Parameter item: the item to read.
/// - Returns: true for a `.button(.appCommand)` item, false for every other item.
private func isAppCommand(_ item: BarItem) -> Bool {
    if case .button(.appCommand) = item.kind {
        return true
    }
    return false
}

/// One key button entry of a synthetic preset, named `title` with a symbol and `units` grid units wide.
///
/// - Parameters:
///   - id: the item id of the entry.
///   - title: the word the entry shows.
///   - units: the grid units the entry takes.
///   - keyCode: the key the entry presses.
/// - Returns: the preset entry.
private func presetButton(id: String, title: String, units: Int, keyCode: UInt16) -> AppPresetButton {
    AppPresetButton(
        item: BarItem(
            id: id, kind: .button(.keystroke(keyCode: keyCode, modifiers: [.command])), title: title,
            symbol: "square", width: .fixed(WidthUnits.width(units: units))),
        help: "Do \(title)"
    )
}

/// One spacer entry of a synthetic preset, the 1 unit gap every real preset uses, with the "" help a spacer
/// has, which `AppPresetButton` requires.
///
/// - Parameter id: the item id of the entry, "app.<app>.gap<number>" as in the real presets.
/// - Returns: the preset entry.
private func presetGap(id: String) -> AppPresetButton {
    AppPresetButton(item: BarItem(id: id, kind: .spacer, width: .fixed(WidthUnits.width(units: 1))), help: "")
}

/// A synthetic preset that ends in two spacers: a key button, a spacer, another key button, and then two more
/// spacers, the one shape whose trailing spacers a copy has to trim.
private let trailingGapPreset = AppPreset(
    bundleID: "test.app", name: "Test",
    buttons: [
        presetButton(id: "app.test.first", title: "First", units: 3, keyCode: 33),
        presetGap(id: "app.test.gap1"),
        presetButton(id: "app.test.second", title: "Second", units: 3, keyCode: 30),
        presetGap(id: "app.test.gap2"), presetGap(id: "app.test.gap3")
    ]
)

/// What Edit Bar does with an app's built-in view when the user copies it into a group: the items it stores,
/// the pixels it draws, its name and its symbol, the tiles it still offers, and the rule that marks a placed
/// preset button. Pure rules over the four shipped presets, so every width is the app's own.
@Suite("The rules of an app's copy")
struct AppCopyTests {
    /// Input: every app, a copy built at the three widths of its preset, `wide`, `compact` and `tooNarrow`,
    /// and each of them drawn again at the width it was built for. Expected: at those three widths the drawn
    /// items are the items the app's view shows, the More taken out, and the drawn row is not compact at
    /// `wide` and is compact at both `compact` and `tooNarrow`. Why: a copy and the built-in view are the
    /// same pixels, and the bar draws them through the one `AppViewFit.row`, so a copy can never
    /// draw a row the app's own view would not draw there. The sweep after it reads every whole width.
    @Test("a copy draws the very items the app's view shows, at the wide, compact and too-narrow widths")
    func aCopyDrawsWhatTheAppViewShows() {
        for preset in AppPresets.all {
            let sizes = widths(for: preset)
            let rows = [(sizes.wide, false), (sizes.compact, true), (sizes.tooNarrow, true)]
            for (width, isCompact) in rows {
                let items = AppCopy.fittedItems(of: preset, width: width)
                let drawn = AppCopy.drawn(of: copy(of: preset, items: items), width: width)
                #expect(drawn.items == appViewItems(of: preset, width: width), "\(preset.name) at \(width)")
                #expect(drawn.isCompact == isCompact, "\(preset.name) at \(width)")
            }
        }
    }

    /// Input: every app, and every whole width from 0 to 1400: a copy of that app made at the width and drawn
    /// at that width, beside the app's built-in view at that same width. Expected: at every one of those
    /// widths the drawn items are the items of the view without its More, and the drawn row is compact
    /// exactly when the view is compact, so the widths that differ are collected per app into one failure.
    /// Why: a copy and the built-in view are the same pixels, so a copy shows icons only wherever
    /// the view does. Judging the stored items alone is not enough: between the width its compact row needs
    /// and the width its full row needs the view is already compact while the copy's own row still fits, so a
    /// copy would draw labels where its app draws icons.
    @Test("a copy draws what the app's view shows at every whole width from 0 to 1400")
    func aCopyDrawsWhatItsAppViewShowsAtEveryWholeWidth() {
        for preset in AppPresets.all {
            var mismatches: [Int] = []
            for whole in 0...1400 {
                let width = CGFloat(whole)
                let items = AppCopy.fittedItems(of: preset, width: width)
                let drawn = AppCopy.drawn(of: copy(of: preset, items: items), width: width)
                let shown = AppViewFit.fit(preset.items, keptTitles: preset.keptTitles, width: width, page: 0)
                let viewItems = appViewItems(of: preset, width: width)
                if drawn.items != viewItems || drawn.isCompact != shown.isCompact {
                    mismatches.append(whole)
                }
            }
            #expect(mismatches.isEmpty, "\(preset.name) differs from its app view at widths \(mismatches)")
        }
    }

    /// Input: every app, and the items a copy of it holds at `wide`, at `compact` and at `tooNarrow`.
    /// Expected: every stored id is one of the ids the app's view shows at that width, every stored item is
    /// the preset's own item of that id with its full title and its full width, and none of them is an app
    /// command button. At `wide` and at `compact` the stored ids are the preset's ids in order, since every
    /// preset ends in a button, and at `tooNarrow` they are a prefix of them, fewer than the preset holds.
    /// Why: a copy stores full items, so a wider bar shows the labels again, and a button that is not
    /// switched on in the built-in view is not switched on by copying, nor is any app command item.
    @Test("the items a copy stores are the preset's own, full, and never an app command")
    func theStoredItemsAreThePresetsOwn() throws {
        for preset in AppPresets.all {
            let sizes = widths(for: preset)
            for width in [sizes.wide, sizes.compact, sizes.tooNarrow] {
                let stored = AppCopy.fittedItems(of: preset, width: width)
                let shown = appViewItems(of: preset, width: width).map(\.id)
                #expect(stored.map(\.id).allSatisfy { shown.contains($0) }, "\(preset.name)")
                #expect(stored.allSatisfy { !isAppCommand($0) }, "\(preset.name)")
                for item in stored {
                    let found = preset.items.first { $0.id == item.id }
                    let original = try #require(found, "\(preset.name) holds \(item.id)")
                    #expect(item == original, "\(preset.name), \(item.id)")
                }
                if width == sizes.tooNarrow {
                    #expect(stored.count < preset.items.count, "\(preset.name) holds fewer than the preset")
                    let prefix = preset.items.prefix(stored.count).map(\.id)
                    #expect(stored.map(\.id) == prefix, "\(preset.name) keeps the first page in order")
                } else {
                    #expect(stored.map(\.id) == preset.items.map(\.id), "\(preset.name) keeps every item")
                }
            }
        }
    }

    /// Input: a synthetic preset of a key button, a spacer, another key button and two trailing spacers, in a
    /// bar as wide as its own full row needs. Expected: three items, the first button, the spacer between the
    /// two buttons and the second button, with both trailing spacers gone. Why: a copy holds what the app's
    /// view shows, and a row of spacers at its end is not shown, so a copy of a preset that ends in spacers
    /// does not carry them.
    @Test("trailing spacers are trimmed from a copy and a spacer between two buttons stays")
    func trailingSpacersAreTrimmedAndMiddleSpacersStay() {
        let width = AppViewFit.rowWidth(of: trailingGapPreset.items)
        let fitted = AppCopy.fittedItems(of: trailingGapPreset, width: width)
        #expect(fitted.map(\.id) == ["app.test.first", "app.test.gap1", "app.test.second"])
    }

    /// Input: Chrome, a preset whose last entry is a key button, at the width its own full row needs.
    /// Expected: all sixteen of its entries, the last one being "app.chrome.new-window". Why: the trimming of
    /// trailing spacers stops at the last button, which the app's view shows, so a copy of Chrome holds every
    /// Chrome button.
    @Test("a preset that ends in a button is not trimmed at all")
    func aPresetThatEndsInAButtonIsNotTrimmed() throws {
        let chrome = try #require(AppPresets.preset(for: chromeBundleID))
        let width = AppViewFit.rowWidth(of: chrome.items)
        let fitted = AppCopy.fittedItems(of: chrome, width: width)
        #expect(fitted.count == chrome.items.count, "every entry of the preset is held")
        #expect(fitted.last?.id == "app.chrome.new-window", "the last button stays last")
    }

    /// Input: the Chrome preset and the groups a file may already hold: none, one named "Chrome", both
    /// "Chrome" and "Chrome 2", one named "chrome" in lower case, and both "Chrome" and "Chrome 3". Expected:
    /// "Chrome", "Chrome 2", "Chrome 3", "Chrome 2" and "Chrome 2", and the Safari preset in the same list is
    /// named "Safari". Why: a copy is named after its app and two groups never carry one name, so the first
    /// free number is filled and the spelling of a name already used does not matter.
    @Test("a copy is named after its app, with the first free number when the name is taken")
    func aCopyIsNamedAfterItsApp() throws {
        let chrome = try #require(AppPresets.preset(for: chromeBundleID))
        let safari = try #require(AppPresets.preset(for: safariBundleID))
        let taken = [testGroup(id: "one", name: "Chrome"), testGroup(id: "two", name: "Chrome 2")]
        let withThree = [testGroup(id: "one", name: "Chrome"), testGroup(id: "three", name: "Chrome 3")]
        #expect(AppCopy.name(for: chrome, in: []) == "Chrome", "no group takes the name")
        #expect(AppCopy.name(for: chrome, in: [testGroup(id: "one", name: "Chrome")]) == "Chrome 2")
        #expect(AppCopy.name(for: chrome, in: taken) == "Chrome 3", "the highest number is the next one")
        #expect(
            AppCopy.name(for: chrome, in: [testGroup(id: "low", name: "chrome")]) == "Chrome 2",
            "the case of a taken name does not matter"
        )
        #expect(AppCopy.name(for: chrome, in: withThree) == "Chrome 2", "the free number is filled")
        #expect(AppCopy.name(for: safari, in: taken) == "Safari", "another app takes another name")
    }

    /// Input: a group named "Chrome" with no app, a group that carries Chrome under another name, a group
    /// marked for Safari, and no groups at all. Expected: nil, the group that carries Chrome, nil and nil.
    /// Why: only the `app` mark makes a group a copy, so a group that only looks like one is never
    /// opened as one, and an app whose groups are all elsewhere has no copy to open.
    @Test("only a group that carries the app is the copy of that app")
    func onlyACarrierGroupIsTheCopy() {
        let namedOnly = testGroup(id: "notes", name: "Chrome", items: [customButton()])
        let carrier = testGroup(id: "chrome-copy", name: "Chrome Tabs", app: chromeBundleID)
        let safariCopy = testGroup(id: "safari-copy", name: "Safari", app: safariBundleID)
        #expect(AppCopy.find(for: chromeBundleID, in: [namedOnly], picked: nil) == nil, "no app, no copy")
        #expect(
            AppCopy.find(for: chromeBundleID, in: [carrier], picked: nil)?.id == carrier.id,
            "the mark is what counts, not the name"
        )
        #expect(AppCopy.find(for: chromeBundleID, in: [safariCopy], picked: nil) == nil, "another app")
        #expect(AppCopy.find(for: chromeBundleID, in: [], picked: nil) == nil, "no groups at all")
    }

    /// Input: two groups that both carry Chrome, and to pick: the id of the second, nil, the id of a plain
    /// group, the id of a group marked for Safari, and an id no group has. Expected: the second group when
    /// the pick is its id, and the first in file order for every other pick. Why: the app's saved view id is
    /// the copy Edit Bar opens, and a pick that names no copy leaves the first group in file order that
    /// carries the app.
    @Test("the picked view is the copy, and a pick elsewhere leaves the first in file order")
    func thePickedGroupIsTheCopy() {
        let first = testGroup(id: "chrome-one", name: "Chrome", app: chromeBundleID)
        let second = testGroup(id: "chrome-two", name: "Chrome Tabs", app: chromeBundleID)
        let plain = testGroup(id: "notes", name: "Notes")
        let safari = testGroup(id: "safari-copy", name: "Safari", app: safariBundleID)
        let groups = [first, second]
        let picked = AppCopy.find(for: chromeBundleID, in: groups, picked: second.id.rawValue)
        #expect(picked?.id == second.id, "the picked group is the copy")
        #expect(AppCopy.find(for: chromeBundleID, in: groups, picked: nil)?.id == first.id, "no pick")
        #expect(
            AppCopy.find(for: chromeBundleID, in: groups, picked: plain.id.rawValue)?.id == first.id,
            "a plain group is no copy"
        )
        #expect(
            AppCopy.find(for: chromeBundleID, in: groups, picked: safari.id.rawValue)?.id == first.id,
            "a copy of another app is no copy of this one"
        )
        #expect(
            AppCopy.find(for: chromeBundleID, in: groups, picked: "no-such-group")?.id == first.id,
            "a pick of no existing group"
        )
    }

    /// Input: a group marked for Chrome, a group with no app, and a group marked for an app with no preset.
    /// Expected: the Chrome preset, nil and nil. Why: a copy is only a view of the app's built-in view, and
    /// only an app a preset belongs to has one.
    @Test("the preset of a group is the preset of the app it carries, and nothing else")
    func thePresetOfAGroup() throws {
        let chrome = try #require(AppPresets.preset(for: chromeBundleID))
        let carrier = testGroup(id: "chrome-copy", name: "Chrome", app: chromeBundleID)
        #expect(AppCopy.preset(of: carrier) == chrome, "the group marks Chrome")
        #expect(AppCopy.preset(of: testGroup(id: "notes", name: "Notes")) == nil, "no app, no preset")
        #expect(
            AppCopy.preset(of: testGroup(id: "other", name: "Other", app: unknownBundleID)) == nil,
            "an app with no preset has none"
        )
    }

    /// Input: the four built-in presets, and a synthetic preset of an app no preset belongs to. Expected:
    /// "globe" for Chrome, "safari" for Safari, "terminal" for Herdr, "rectangle.3.group" for Rex, and the
    /// default symbol of a group for the unknown app. Why: a copy is marked with the symbol of its app, so
    /// the four built-in views are told apart on the bar, and an app with no symbol of its own gets no
    /// invented one.
    @Test("a copy is marked with the symbol of its app")
    func theSymbolOfACopy() throws {
        let chrome = try #require(AppPresets.preset(for: chromeBundleID))
        let safari = try #require(AppPresets.preset(for: safariBundleID))
        let herdr = try #require(AppPresets.preset(for: herdrBundleID))
        let rex = try #require(AppPresets.preset(for: "com.superlogical.rex"))
        #expect(AppCopy.symbol(for: chrome) == "globe", "Chrome")
        #expect(AppCopy.symbol(for: safari) == "safari", "Safari")
        #expect(AppCopy.symbol(for: herdr) == "terminal", "Herdr")
        #expect(AppCopy.symbol(for: rex) == "rectangle.3.group", "Rex")
        let unknown = AppPreset(bundleID: unknownBundleID, name: "Other", buttons: [])
        #expect(AppCopy.symbol(for: unknown) == BarGroup.defaultSymbol, "no symbol of its own")
    }

    /// Input: Chrome, and tiles placed on a copy of it: none, the first three entries of the preset together
    /// with a custom button, a placed spacer, and every entry of the preset. Expected: every button of the
    /// preset, the buttons after its first two, every button, and every button again, none of them ever a
    /// spacer. Why: the tiles a copy still offers are the preset buttons that are not on the group, in preset
    /// order, and a spacer is a gap of the built-in view, not a tile of its own.
    @Test("the tiles a copy still offers are the preset buttons that are not on it")
    func theLeftoversAreThePresetButtonsNotPlaced() throws {
        let chrome = try #require(AppPresets.preset(for: chromeBundleID))
        let everyButton = chrome.items.filter { !isSpacer($0) }
        #expect(AppCopy.leftovers(of: chrome, placed: []) == everyButton, "nothing is placed yet")
        let placed = Array(chrome.items.prefix(3)) + [customButton()]
        let leftovers = AppCopy.leftovers(of: chrome, placed: placed)
        #expect(leftovers == Array(everyButton.dropFirst(2)), "the two placed buttons are gone")
        #expect(leftovers.allSatisfy { !isSpacer($0) }, "a spacer is never offered")
        let gap = try #require(chrome.items.first { $0.id == "app.chrome.gap1" })
        #expect(AppCopy.leftovers(of: chrome, placed: [gap]) == everyButton, "a placed gap offers nothing")
        #expect(AppCopy.leftovers(of: chrome, placed: chrome.items).isEmpty, "every button is on it")
    }

    /// Input: a Chrome key button, a Herdr button that types a word, an app command button that carries the
    /// id of a Herdr key button, a custom button and a preset spacer, each on its own and in a group of
    /// another kind. Expected: true for the two preset buttons, in any group, and false for the app command
    /// button, the custom button and the spacer. Why: a preset button on a bar is a key or a typed word of a
    /// preset wherever it sits, while an app command button acts on its app from anywhere by its own design
    /// and is not covered.
    @Test("a preset button is a key or a typed word of a preset, in any group")
    func thePresetButtonRule() throws {
        let chrome = try #require(AppPresets.preset(for: chromeBundleID))
        let back = try #require(chrome.items.first { $0.id == "app.chrome.back" })
        let gap = try #require(chrome.items.first { $0.id == "app.chrome.gap1" })
        let approve = try #require(AppPresets.button(id: "app.herdr.approve")).item
        let splitRight = BarItem(
            id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")))
        #expect(AppCopy.isPresetButton(back), "a Chrome key button")
        #expect(AppCopy.isPresetButton(approve), "a Herdr button that types a word")
        let inNotes = testGroup(id: "notes", name: "Notes", items: [back])
        #expect(AppCopy.isPresetButton(inNotes.items[0]), "the rule reads the item, in any group")
        #expect(!AppCopy.isPresetButton(splitRight), "an app command is no preset button")
        #expect(!AppCopy.isPresetButton(customButton()), "a custom id is no preset button")
        #expect(!AppCopy.isPresetButton(gap), "a spacer is no button")
    }

    /// Input: a list holding a Chrome key button, a Herdr button that types a word, an app command button, a
    /// custom button and a preset spacer, and again every entry of the Herdr preset. Expected: the help of
    /// the two preset buttons and nothing else, the three ids that type a word kept and no other id, and the
    /// bundle id of the button's own preset as its press target, nil for the rest. Why: a preset button on a
    /// bar takes the help, the kept title and the press target of its preset in any group, and a copy's app
    /// buttons work only while their app is in front.
    @Test("a placed preset button takes the help, the kept title and the target of its preset")
    func thePresetButtonRulesOfAPlacedButton() throws {
        let chrome = try #require(AppPresets.preset(for: chromeBundleID))
        let herdr = try #require(AppPresets.preset(for: herdrBundleID))
        let back = try #require(chrome.items.first { $0.id == "app.chrome.back" })
        let gap = try #require(chrome.items.first { $0.id == "app.chrome.gap1" })
        let approve = try #require(herdr.items.first { $0.id == "app.herdr.approve" })
        let typedHelp = try #require(herdr.help["app.herdr.approve"])
        let splitRight = BarItem(
            id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")))
        let items = [back, approve, splitRight, customButton(), gap]
        #expect(
            AppCopy.help(for: items) == ["app.chrome.back": "Go back", "app.herdr.approve": typedHelp],
            "only the preset buttons of the list have a help"
        )
        let kept = AppCopy.keptTitles(for: items + herdr.items)
        #expect(
            kept == ["app.herdr.approve", "app.herdr.disapprove", "app.herdr.elaborate"],
            "the buttons that type a word keep their title"
        )
        #expect(!kept.contains("app.herdr.tabs"), "a key button keeps none")
        #expect(!kept.contains("my-own"), "a custom button keeps none")
        #expect(AppCopy.pressTarget(for: back) == chromeBundleID, "the Chrome button presses for Chrome")
        #expect(AppCopy.pressTarget(for: approve) == herdrBundleID, "the Herdr button presses for Herdr")
        #expect(AppCopy.pressTarget(for: splitRight) == nil, "an app command has no press target")
        #expect(AppCopy.pressTarget(for: customButton()) == nil, "a custom button has none")
        #expect(AppCopy.pressTarget(for: gap) == nil, "a spacer has none")
    }

    /// Input: a copy of Herdr holding every entry of its preset, drawn at the width its compact row needs.
    /// Expected: a compact row that keeps the words "Approve", "Disapprove" and "Elaborate" and nothing else,
    /// the three words of the buttons that type, while "app.herdr.tabs" shows its icon alone at 2 grid units.
    /// Why: a button that types a word is the one button that cannot be shortened to its icon without losing
    /// what it does, so the compact row keeps its title and its width.
    @Test("a compact copy keeps the words of the buttons that type a word")
    func aCompactCopyKeepsTheTypedWords() throws {
        let herdr = try #require(AppPresets.preset(for: herdrBundleID))
        let sizes = widths(for: herdr)
        let stored = AppCopy.fittedItems(of: herdr, width: sizes.wide)
        let drawn = AppCopy.drawn(of: copy(of: herdr, items: stored), width: sizes.compact)
        #expect(drawn.isCompact, "Herdr's compact row")
        let words = drawn.items.map(\.title).filter { !$0.isEmpty }
        #expect(words == ["Approve", "Disapprove", "Elaborate"], "the three typed words stay on the bar")
        let tabs = try #require(drawn.items.first { $0.id == "app.herdr.tabs" })
        #expect(tabs.title.isEmpty, "a button that presses a key shows no word")
        #expect(tabs.width == .fixed(WidthUnits.width(units: 2)), "it shows its icon alone")
    }

    /// Input: a copy of Chrome holding every entry but "app.chrome.address", drawn at Chrome's compact width,
    /// and a copy of Chrome holding only "app.chrome.address" and "app.chrome.bookmark", drawn at that width
    /// and at Chrome's wide one. Expected: the first is compact, equal to the compact row `AppViewFit` gives
    /// those items, with the buttons that have an icon showing no word. The second is icons only at the
    /// compact width, equal to the compact row of `AppViewFit`, although its two buttons do fit there, and it
    /// is full again at the wide width, with its stored items and their words. Why: a copy shows icons only
    /// wherever the built-in view does, the same pixels as the view, and shows the labels again
    /// where the view is full, so a copy never draws labels where its app draws icons.
    @Test("a copy that does not fit draws compact, and a small copy is icons only where the view is compact")
    func aSubsetDrawsCompactWhereTheViewIsCompact() throws {
        let chrome = try #require(AppPresets.preset(for: chromeBundleID))
        let sizes = widths(for: chrome)
        let subset = chrome.items.filter { $0.id != "app.chrome.address" }
        #expect(AppViewFit.rowWidth(of: subset) > sizes.compact, "the subset does not fit full there")
        let drawn = AppCopy.drawn(of: copy(of: chrome, items: subset), width: sizes.compact)
        #expect(drawn.isCompact, "the subset is still too wide for the full row")
        let compact = AppViewFit.row(of: subset, keptTitles: chrome.keptTitles, width: 0)
        #expect(drawn.items == compact.items, "the bar draws the row of AppViewFit")
        let reload = try #require(drawn.items.first { $0.id == "app.chrome.reload" })
        #expect(reload.title.isEmpty, "a button with an icon shows no word")
        #expect(reload.width == .fixed(WidthUnits.width(units: 2)), "and its icon alone")
        let small = chrome.items.filter { $0.id == "app.chrome.address" || $0.id == "app.chrome.bookmark" }
        #expect(AppViewFit.rowWidth(of: small) <= sizes.compact, "two buttons do fit there")
        let drawn2 = AppCopy.drawn(of: copy(of: chrome, items: small), width: sizes.compact)
        #expect(drawn2.isCompact, "the app's view is icons only at this width, so the small copy is too")
        #expect(
            drawn2.items == AppViewFit.row(of: small, keptTitles: chrome.keptTitles, width: 0).items,
            "the small copy draws the compact row of AppViewFit"
        )
        let address = try #require(drawn2.items.first { $0.id == "app.chrome.address" })
        #expect(address.title.isEmpty, "the address button shows no word")
        let wideDrawn = AppCopy.drawn(of: copy(of: chrome, items: small), width: sizes.wide)
        #expect(!wideDrawn.isCompact, "the app's view is full at that width, so the copy is full too")
        #expect(wideDrawn.items == small, "the labels come back on a bar wide enough for them")
    }

    /// Input: a copy of Chrome stored at the width its full row needs, with "app.chrome.address" made 60
    /// points wider than it was, drawn at that width and then at the width the resized row needs. Expected:
    /// at the width it was fitted for the row is compact and the resized button shows its icon alone at 2
    /// grid units, and on the wider bar the row is drawn whole with the resized items as they are stored.
    /// Why: a copy holds the widths the user set, so a button made wider pushes the row out of the bar, and a
    /// bar wide enough shows the row and the width again.
    @Test("a resized copy draws compact on the bar it was fitted for and full again on a wider one")
    func aResizedCopyDrawsCompactThenFull() throws {
        let chrome = try #require(AppPresets.preset(for: chromeBundleID))
        let sizes = widths(for: chrome)
        let stored = AppCopy.fittedItems(of: chrome, width: sizes.wide)
        let address = try #require(stored.first { $0.id == "app.chrome.address" })
        let wider = BarItem(
            id: address.id, kind: address.kind, title: address.title, symbol: address.symbol,
            width: .fixed(address.width.preferred + 60))
        let items = stored.map { $0.id == address.id ? wider : $0 }
        let group = copy(of: chrome, items: items)
        let tight = AppCopy.drawn(of: group, width: sizes.wide)
        #expect(tight.isCompact, "the wider button does not fit the bar the copy was made for")
        let drawn = try #require(tight.items.first { $0.id == address.id })
        #expect(drawn.title.isEmpty, "the resized button shows its icon alone")
        #expect(drawn.width == .fixed(WidthUnits.width(units: 2)), "at the compact width")
        let roomy = AppCopy.drawn(of: group, width: AppViewFit.rowWidth(of: items))
        #expect(!roomy.isCompact, "the wider bar holds the whole row")
        #expect(roomy.items == items, "the width the user set shows again")
    }

    /// Input: a group with no app and a group marked for an app with no preset, each holding two buttons of 5
    /// grid units, drawn in a bar of width 0. Expected: the group's own items unchanged and not compact, in
    /// both groups. Why: only a copy of a built-in view is compacted, so an ordinary group and a group whose
    /// app has no built-in view keep the items and the widths they were saved with, however narrow the bar
    /// is.
    @Test("a group that is no app's copy is drawn as it is stored, at any width")
    func aGroupThatIsNoCopyIsDrawnUnchanged() {
        let buttons = [
            BarItem(
                id: "wide-one", kind: .button(.keystroke(keyCode: 33, modifiers: [.command])), title: "One",
                symbol: "square", width: .fixed(WidthUnits.width(units: 5))),
            BarItem(
                id: "wide-two", kind: .button(.keystroke(keyCode: 30, modifiers: [.command])), title: "Two",
                symbol: "square", width: .fixed(WidthUnits.width(units: 5)))
        ]
        let plain = testGroup(id: "notes", name: "Notes", items: buttons)
        let unknown = testGroup(id: "other", name: "Other", items: buttons, app: unknownBundleID)
        for group in [plain, unknown] {
            let drawn = AppCopy.drawn(of: group, width: 0)
            #expect(drawn.items == buttons, "\(group.name) keeps its items")
            #expect(!drawn.isCompact, "\(group.name) is no app view, so it is never compacted")
        }
    }
}
