import CoreGraphics
import Testing

@testable import TouchbaraCore

/// What the bar draws of one group, and the words its buttons read: `GroupDrawing`.
/// A group that is no copy draws its items as they are. A copy draws the row `AppCopy.drawn(of:width:)` gives,
/// so the bar and the Edit Bar's fit checks read one row. A preset button, in any group, takes its preset help
/// and keeps its title when its preset says so. A compact button with no preset help is named by its full title
/// from the stored group, since a compact row blanks that title. The widths are whole widths or the widths a real
/// preset's row needs.

/// A button of the user's own: a keystroke whose id no preset holds, with a symbol, `title` and a width of three units.
///
/// - Parameters:
///   - id: the id of the item, "my-own" unless a test asks for another.
///   - title: the title of the button, "Own" unless a test asks for another.
/// - Returns: the custom button.
private func ownButton(id: String = "my-own", title: String = "Own") -> BarItem {
    BarItem(
        id: id, kind: .button(.keystroke(keyCode: 33, modifiers: [.command])), title: title,
        symbol: "square", width: .fixed(WidthUnits.width(units: 3)))
}

/// A group of `items`, named "Group", that carries `app` as its mark, or no mark for an ordinary group.
///
/// - Parameters:
///   - items: the items the group stores, in bar order.
///   - app: the bundle id the group carries under `app`, nil for an ordinary group.
/// - Returns: the group.
private func group(_ items: [BarItem], app: String? = nil) -> BarGroup {
    BarGroup(id: GroupID("drawing-group")!, name: "Group", items: items, app: app)
}

/// True when `item` is a spacer, the one kind a compact row leaves alone.
///
/// - Parameter item: the item to read.
/// - Returns: true for a spacer, false for every other item.
private func isSpacer(_ item: BarItem) -> Bool {
    if case .spacer = item.kind {
        return true
    }
    return false
}

/// The first preset button that keeps its title, which is a button that types a word.
///
/// - Returns: the entry of that button in its preset.
/// - Throws: a failed requirement when no preset holds a button that keeps its title.
private func typingButton() throws -> AppPresetButton {
    try #require(AppPresets.all.flatMap(\.buttons).first { $0.keepsTitle })
}

/// The first preset button that does not keep its title, which is a keystroke of an app.
///
/// - Parameter preset: the app whose buttons are searched.
/// - Returns: the entry of that button in the preset.
/// - Throws: a failed requirement when the preset holds no such button.
private func keystrokeButton(of preset: AppPreset) throws -> AppPresetButton {
    try #require(preset.buttons.first { !$0.keepsTitle && AppCopy.isPresetButton($0.item) })
}

/// What the bar draws of groups and the words of their buttons.
@Suite("What the bar draws of a group, and the words its buttons read")
struct GroupDrawingTests {
    // Input: an ordinary group holding a keystroke of Chrome, a button of the user's own and a spacer, drawn at
    // width 0 and at 1470 points. Expected: the drawn items are the stored items at both widths. Why: a group
    // that is no copy is never compacted, so only the row of a copy changes what the bar draws.
    @Test("an ordinary group draws its items as they are at every width")
    func anOrdinaryGroupDrawsItsItemsAsTheyAre() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let stored = [try keystrokeButton(of: chrome).item, ownButton(), BarItem(id: "gap", kind: .spacer)]
        let ordinary = group(stored)
        #expect(GroupDrawing(group: ordinary, width: 0).items == stored, "the narrowest width")
        #expect(GroupDrawing(group: ordinary, width: 1470).items == stored, "a wide width")
    }

    // Input: a copy of Chrome that holds all of Chrome's items, drawn at the width Chrome's full row needs
    // exactly. Expected: the drawn items are the stored items, with their titles. Why: a copy whose app's view is
    // full at the bar's width shows its own items whole, as the app view does.
    @Test("a copy whose app's view is full draws its own items whole")
    func aCopyWhoseAppViewIsFullDrawsItsOwnItemsWhole() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let copy = group(chrome.items, app: chrome.bundleID)
        let full = AppViewFit.rowWidth(of: chrome.items)
        #expect(GroupDrawing(group: copy, width: full).items == chrome.items)
    }

    // Input: a copy of Chrome that holds all of Chrome's items, drawn at width 0. Expected: the drawn items are the
    // row `AppViewFit.row` gives for them, and every button that is not kept and has an icon is icons alone with no
    // title, while the kept buttons keep theirs. Why: a compact copy draws the same compact row as the app view it
    // copies.
    @Test("a compact copy draws the compact row, icons alone except the kept titles and the spacers")
    func aCompactCopyDrawsTheCompactRow() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let copy = group(chrome.items, app: chrome.bundleID)
        let drawn = GroupDrawing(group: copy, width: 0).items
        let row = AppViewFit.row(of: chrome.items, keptTitles: chrome.keptTitles, width: 0).items
        #expect(drawn == row)
        let iconsOnly = drawn.filter {
            !isSpacer($0) && $0.hasIconSource && !chrome.keptTitles.contains($0.id)
        }
        for item in iconsOnly {
            #expect(item.title.isEmpty, "\(item.id) shows its icon alone")
        }
        for item in drawn where chrome.keptTitles.contains(item.id) {
            #expect(!item.title.isEmpty, "\(item.id) keeps its title")
        }
    }

    // Input: a compact copy of Chrome that holds all of Chrome's items. Expected: the words are Chrome's preset
    // help, one word for each button that has help. Why: a compact button shows no title, so its preset help is its
    // tooltip and its accessible name.
    @Test("a compact copy names each of its buttons by the preset help")
    func aCompactCopyNamesEachButtonByItsPresetHelp() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let copy = group(chrome.items, app: chrome.bundleID)
        #expect(GroupDrawing(group: copy, width: 0).help == chrome.help)
    }

    // Input: a compact copy of Chrome that also holds a button of the user's own, titled "Own", with no preset
    // help. Expected: that button's word is "Own", its full title from the stored group, since the compact row
    // blanked it. Why: a compact button with no preset help must not be blank or named by its raw id.
    @Test("a compact button with no preset help is named by its full title from the stored group")
    func aCompactButtonWithNoPresetHelpIsNamedByItsFullTitle() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let copy = group(chrome.items + [ownButton(title: "Own")], app: chrome.bundleID)
        let drawing = GroupDrawing(group: copy, width: 0)
        #expect(drawing.items.first { $0.id == "my-own" }?.title == "", "the compact row blanks the title")
        #expect(drawing.help["my-own"] == "Own")
    }

    // Input: a compact copy holding a button of the user's own with no symbol, titled "Text". Expected: the button
    // keeps its title in the drawn row and has no word of its own, since its title is what it shows. Why: the
    // compact row compacts only what has an icon, so a button with no icon keeps the title that names it.
    @Test("a compact copy keeps the title of a button that has no icon, and gives it no word")
    func aCompactCopyKeepsTheTitleOfAButtonWithNoIcon() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let plain = BarItem(
            id: "my-text", kind: .button(.typeText("hello", pressReturn: false)), title: "Text", symbol: nil,
            width: .fixed(WidthUnits.width(units: 3)))
        let drawing = GroupDrawing(group: group(chrome.items + [plain], app: chrome.bundleID), width: 0)
        #expect(drawing.items.first { $0.id == "my-text" }?.title == "Text")
        #expect(drawing.help["my-text"] == nil)
    }

    // Input: a compact copy of the app whose preset holds a button that keeps its title, the kind that types a
    // word. Expected: the button keeps its title, is in the kept titles, and reads its preset help. Why: a kept
    // title is the one word an icon cannot say, so a compact copy keeps it as the app view does.
    @Test("a kept title of a preset button stays in a compact copy and the button reads its preset help")
    func aKeptTitleStaysInACompactCopy() throws {
        let typing = try typingButton()
        let preset = try #require(AppPresets.preset(holdingButton: typing.item.id))
        let drawing = GroupDrawing(group: group(preset.items, app: preset.bundleID), width: 0)
        #expect(drawing.items.first { $0.id == typing.item.id }?.title == typing.item.title)
        #expect(drawing.keptTitles.contains(typing.item.id))
        #expect(drawing.help[typing.item.id] == typing.help)
    }

    // Input: an ordinary group holding a keystroke of Chrome and a typing button of a preset, with no app mark.
    // Expected: both buttons read their preset help, and only the typing button is a kept title. Why: a preset
    // button keeps its help and its title in any group, since the group it sits in does not change what it does.
    @Test(
        "a preset button in an ordinary group reads its preset help and only a typing button keeps its title")
    func aPresetButtonInAnOrdinaryGroupReadsItsHelp() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let keystroke = try keystrokeButton(of: chrome)
        let typing = try typingButton()
        let drawing = GroupDrawing(group: group([keystroke.item, typing.item]), width: 1470)
        #expect(drawing.help[keystroke.item.id] == keystroke.help)
        #expect(drawing.help[typing.item.id] == typing.help)
        #expect(drawing.keptTitles == [typing.item.id])
    }

    // Input: an ordinary group holding a button of the user's own only. Expected: no word and no kept title. Why:
    // a button that no preset holds keeps the words of its own, so the bar names it by its title as before.
    @Test("a button of the user's own in an ordinary group has no preset help and keeps no title")
    func aButtonOfTheUsersOwnHasNoPresetHelp() {
        let drawing = GroupDrawing(group: group([ownButton()]), width: 1470)
        #expect(drawing.help.isEmpty)
        #expect(drawing.keptTitles.isEmpty)
    }

    // Input: an ordinary group holding an app command button whose id is the id of a preset keystroke. Expected:
    // the button reads no preset help and is no kept title. Why: an app command acts on its app from anywhere by
    // its own design, so the preset's words never name it.
    @Test("an app command button that carries a preset button's id reads no preset help")
    func anAppCommandButtonWithAPresetIdReadsNoPresetHelp() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let presetID = try keystrokeButton(of: chrome).item.id
        let command = BarItem(
            id: presetID, kind: .button(.appCommand(button: "herdr.split")), title: "Split", symbol: nil,
            width: .fixed(WidthUnits.width(units: 3)))
        let drawing = GroupDrawing(group: group([command]), width: 1470)
        #expect(drawing.help[presetID] == nil)
        #expect(!drawing.keptTitles.contains(presetID))
    }

    // Input: a compact copy holding a button with an empty title, no preset help and an icon. Expected: the button
    // has no word, since neither the drawn title nor the stored title says anything. Why: an empty word would be a
    // blank tooltip, so a button with no words at all gets no entry.
    @Test("a compact button with no title and no preset help gets no word")
    func aCompactButtonWithNoTitleGetsNoWord() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let drawing = GroupDrawing(
            group: group(chrome.items + [ownButton(title: "")], app: chrome.bundleID), width: 0)
        #expect(drawing.help["my-own"] == nil)
    }

    // Input: a group marked for an app no preset belongs to, holding a button of the user's own, drawn at width 0.
    // Expected: the items are the stored items unchanged, and no word is given. Why: a mark with no preset is no
    // copy, so the copy rule never compacts it.
    @Test("a group marked for an app with no preset is drawn as an ordinary group")
    func aGroupMarkedForAnAppWithNoPresetIsDrawnAsOrdinary() {
        let stored = [ownButton()]
        let drawing = GroupDrawing(group: group(stored, app: "com.example.none"), width: 0)
        #expect(drawing.items == stored)
        #expect(drawing.help.isEmpty)
    }

    // Input: a copy of each built-in app that holds all of the app's items, drawn at every whole width from 0 to
    // 1400. Expected: at every width the drawn items are the row `AppCopy.drawn` gives, they keep the stored ids in
    // the stored order, and no word is empty. Why: the bar and the Edit Bar's fit checks read one row at every
    // width, and a copy keeps its ids so an index of the drawn row is an index of the stored items.
    @Test(
        "at every whole width from 0 to 1400 a copy draws the row its copy rule gives, with the stored ids in order"
    )
    func aCopyDrawsTheRowItsCopyRuleGivesAtEveryWidth() {
        var failures: [String] = []
        for preset in AppPresets.all {
            let copy = group(preset.items, app: preset.bundleID)
            let storedIDs = preset.items.map(\.id)
            for whole in 0...1400 {
                let width = CGFloat(whole)
                let drawing = GroupDrawing(group: copy, width: width)
                if drawing.items != AppCopy.drawn(of: copy, width: width).items {
                    failures.append("\(preset.name) at \(whole): not the copy rule's row")
                }
                if drawing.items.map(\.id) != storedIDs {
                    failures.append("\(preset.name) at \(whole): the ids or their order changed")
                }
                if drawing.help.values.contains(where: \.isEmpty) {
                    failures.append("\(preset.name) at \(whole): a word is empty")
                }
            }
        }
        #expect(failures.isEmpty, "\(failures.prefix(5))")
    }
}
