import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// An Edit session that shows a copy of an app's built-in view: the copy is an ordinary group
/// whose `app` carries the bundle id of its app, so the session lays out, and every one of its fit checks,
/// drop indices, dropped counts, swap targets, tile lists and resets reads the row the bar DRAWS of the
/// copy, `AppCopy.drawn(of:width:)`, and not the full row the copy stores. A copy is compact wherever its
/// app's built-in view is compact at the width of the bar, so a copy that does not fit full still fits
/// compact, and the bar draws it compact.
///
/// Every width here is worked out from the real Chrome preset through `AppViewFit`, never typed in, as
/// `AppCopyTests` does: the full width is the width the preset's own row needs and the compact width the
/// width its compact row needs. Every session is built with `ItemDefaults.pinWidth` and a plain group beside
/// the copy, so the layout of the session is the layout `AppViewFit.rowWidth(of:)` measures and the bar
/// draws the group switch, exactly as a real bar does.
///
/// A copy reads the row the bar draws of it for its insert,
/// dropped count, drop index, swap target, dimmed rows, button refit, tiles and reset. A plain group
/// keeps the rows it always had, and the guards here pin that.

/// The bundle id of Chrome, the app whose built-in view the copy groups of these tests carry.
private let chromeBundleID = "com.google.Chrome"
/// The bundle id of an app no preset belongs to, which makes a group of it no copy at all.
private let unknownBundleID = "com.example.none"
/// The id of the plain group every config here holds beside the copy.
private let notesID = "notes"
/// The id of the copy group, and of its plain twin, which every config here holds.
private let copyID = "chrome-copy"

/// The Chrome preset, read from the presets and never retyped, since every item and every width of these
/// tests is worked out from it.
///
/// - Returns: the Chrome preset.
private func chromePreset() throws -> AppPreset {
    try #require(AppPresets.preset(for: chromeBundleID), "Chrome ships a built-in view")
}

/// The id of the group named `raw`, refused rather than forced when the text is no group id.
///
/// - Parameter raw: the text of the id.
/// - Returns: the group id.
private func groupID(_ raw: String) throws -> GroupID {
    try #require(GroupID(raw), "'\(raw)' is a group id")
}

/// The preset's own item with `id`, so that no test retypes an item of a preset.
///
/// - Parameters:
///   - id: the item id.
///   - preset: the preset that holds it.
/// - Returns: the preset's own item, full and as it ships.
private func presetItem(_ id: String, in preset: AppPreset) throws -> BarItem {
    try #require(preset.items.first { $0.id == id }, "\(preset.name) holds \(id)")
}

/// A button of the user's own, the one kind the keep rule keeps in Hidden.
///
/// - Parameter id: the item id, "my-own" unless a test asks for another.
/// - Returns: the custom button.
private func customButton(id: String = "my-own") -> BarItem {
    BarItem(
        id: id, kind: .button(.keystroke(keyCode: 33, modifiers: [.command])), title: "Own", symbol: "square",
        width: .fixed(WidthUnits.width(units: 3)))
}

/// The plain "Notes" group of every config here, the group a session shows when it shows no copy.
///
/// - Parameter items: its items, one custom button by default.
/// - Returns: the group.
private func notesGroup(items: [BarItem] = [customButton()]) throws -> BarGroup {
    BarGroup(id: try groupID(notesID), name: "Notes", items: items)
}

/// The copy group of every config here: "chrome-copy", named after its app and carrying `app`, the one mark
/// that makes a group the copy of an app. A `nil` app builds the plain twin, the same id, name and items
/// with no app, which is how a test tells a copy from an ordinary group and nothing else.
///
/// - Parameters:
///   - items: the items the group stores.
///   - app: the bundle id the group carries, nil for the plain twin.
/// - Returns: the group.
private func copyGroup(items: [BarItem], app: String?) throws -> BarGroup {
    BarGroup(id: try groupID(copyID), name: "Chrome", items: items, app: app)
}

/// A config of two groups, so the bar draws the group switch: the plain notes group and the copy group.
///
/// - Parameters:
///   - copy: the items the copy stores.
///   - app: the bundle id the copy carries, nil for the plain twin.
///   - notes: the items of the plain group, one custom button by default.
///   - unused: the items Hidden holds.
/// - Returns: the document.
private func config(
    copy: [BarItem], app: String?, notes: [BarItem] = [customButton()], unused: [BarItem] = []
) throws -> ConfigDocument {
    ConfigDocument(
        barHeight: 40, groups: [try notesGroup(items: notes), try copyGroup(items: copy, app: app)],
        unused: unused)
}

/// The session that shows the copy at `width`, with the pin the real bar draws, so the layout of the session
/// is the layout `AppViewFit.rowWidth(of:)` measures. The test fails, and does not crash, when the session
/// cannot be made.
///
/// - Parameters:
///   - config: the document of the two groups.
///   - width: the width of the bar.
///   - appCommandOffers: the tiles of the app in front, none by default.
/// - Returns: the session on the copy group.
private func copySession(
    _ config: ConfigDocument, width: CGFloat, appCommandOffers: [BarItem] = []
) throws -> EditSession {
    try #require(
        EditSession(
            config: config, layer: try groupID(copyID), barWidth: width, pinWidth: ItemDefaults.pinWidth,
            appCommandOffers: appCommandOffers), "the config holds the copy group")
}

/// The session that shows the plain notes group at `width`, with the pin the real bar draws. The test fails,
/// and does not crash, when the session cannot be made.
///
/// - Parameters:
///   - config: the document of the two groups.
///   - width: the width of the bar.
/// - Returns: the session on the notes group.
private func notesSession(_ config: ConfigDocument, width: CGFloat) throws -> EditSession {
    try #require(
        EditSession(
            config: config, layer: try groupID(notesID), barWidth: width, pinWidth: ItemDefaults.pinWidth),
        "the config holds the notes group")
}

/// The width a row of `items` needs, which that row fits exactly.
///
/// - Parameter items: the items of the row, at their preferred widths.
/// - Returns: the width in points.
private func rowWidth(of items: [BarItem]) -> CGFloat {
    AppViewFit.rowWidth(of: items)
}

/// The items of the compact row of `preset`: the row the bar draws of it wherever its built-in view is
/// compact, every button showing its icon alone.
///
/// - Parameter preset: the app whose built-in view is read.
/// - Returns: the compact items, in bar order.
private func compactItems(of preset: AppPreset) -> [BarItem] {
    AppViewFit.row(of: preset.items, keptTitles: preset.keptTitles, width: 0).items
}

/// The width the compact row of `preset` needs, which that row fits exactly.
///
/// - Parameter preset: the app whose built-in view is read.
/// - Returns: the width in points.
private func compactWidth(of preset: AppPreset) -> CGFloat {
    AppViewFit.rowWidth(of: compactItems(of: preset))
}

/// The layout the real bar makes of the compact row of `preset` at `width`: the items, one gap per item, the
/// 192 point right-end block and the two insets, which is the layout `rowWidth(of:)` measures.
///
/// - Parameters:
///   - preset: the app whose built-in view is read.
///   - width: the width of the bar.
/// - Returns: the layout of the compact row.
private func compactLayout(of preset: AppPreset, width: CGFloat) -> LayoutResult {
    LayoutEngine.layout(
        compactItems(of: preset), width: width, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset,
        switchWidth: ItemDefaults.groupSwitchWidth, pinWidth: ItemDefaults.pinWidth)
}

/// The placements the bar draws for the compact row of `preset` at `width`, the items only: the group switch
/// and the pin keep an index at or past the last item and are not items.
///
/// - Parameters:
///   - preset: the app whose built-in view is read.
///   - width: the width of the bar.
/// - Returns: the item placements, in bar order.
private func compactPlacements(of preset: AppPreset, width: CGFloat) -> [Placement] {
    let count = compactItems(of: preset).count
    return compactLayout(of: preset, width: width).placements.filter { $0.index < count }
}

/// How many items the bar drops from the compact row of `preset` at `width`.
///
/// - Parameters:
///   - preset: the app whose built-in view is read.
///   - width: the width of the bar.
/// - Returns: the number of dropped items.
private func compactDropped(of preset: AppPreset, width: CGFloat) -> Int {
    compactLayout(of: preset, width: width).dropped
}

/// The GitHub address the builder button of `aButtonEditJudgesACopyByItsOwnDrawnRow` opens.
///
/// - Returns: the address.
private func githubAddress() throws -> URL {
    try #require(URL(string: "https://github.com"), "the address is well formed")
}

/// "Go" as the builder makes it: the address with the globe, at the 60 point width the builder gives it.
///
/// - Returns: the button.
private func goButton() throws -> BarItem {
    let address = try githubAddress()
    return BarItem(
        id: "button-go", kind: .button(.openURL(address)), title: "Go", symbol: "globe", width: .fixed(60))
}

/// The replacement for "Go": the same address with the title "GitHub" and a star, which needs 4 units.
///
/// - Returns: the button.
private func gitHubButton() throws -> BarItem {
    let address = try githubAddress()
    return BarItem(id: "button-go", kind: .button(.openURL(address)), title: "GitHub", symbol: "star")
}

/// The builder's measure of a title: seven points a character, an 18 point icon and a 4 point gap.
///
/// - Returns: the measure.
private func builderMeasure() -> ButtonWidth {
    ButtonWidth(titleWidth: { CGFloat($0.count) * 7 }, iconWidth: 18, gap: 4)
}

/// Split Right as the app in front offers it: the app command of the Herdr preset, a tile no copy holds.
///
/// - Returns: the tile.
private func splitRight() -> BarItem {
    BarItem(id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")))
}

/// The Edit session of an app's copy reads the row the bar draws of the copy, and not the full row it
/// stores: a copy of an app whose view is compact at the width of the bar is laid out, dropped, swapped,
/// offered, refitted and reset as the compact row it draws.
@Suite("A session that shows a copy of an app's view")
struct EditSessionAppCopyTests {
    /// Input: a copy of Chrome holding every preset item but "app.chrome.new-window", on a bar as wide as
    /// its own full row needs, and the preset's own new-window button inserted after the last item.
    /// Expected: applied, nothing dropped, and the last stored item the preset's own full new-window button.
    /// Why: the app's built-in view is compact at that width, so the bar draws the copy compact, where the
    /// button fits, while a plain group there has no room for one more item of its full row.
    @Test("an insert that fits only the compact row is applied on a copy")
    func insertThatFitsOnlyCompactIsApplied() throws {
        let chrome = try chromePreset()
        let inserted = try presetItem("app.chrome.new-window", in: chrome)
        let items = chrome.items.filter { $0.id != inserted.id }
        let document = try config(copy: items, app: chromeBundleID)
        var session = try copySession(document, width: rowWidth(of: items))
        let index = session.items.count
        #expect(session.insert(inserted, at: index) == .applied, "the compact row has room for it")
        #expect(session.droppedCount == 0, "the drawn row drops nothing")
        #expect(session.items.last == inserted, "the stored item stays the preset's own, full")
    }

    /// Input: the same group with `app: nil`, the same items and the same width, and the same insert.
    /// Expected: refused with barFull. Why: a plain group draws exactly what it stores, so its full row is
    /// the row the fit reads, and that row has no room for one more button.
    @Test("the same insert is refused on a plain group")
    func theSameInsertIsRefusedOnAPlainGroup() throws {
        let chrome = try chromePreset()
        let inserted = try presetItem("app.chrome.new-window", in: chrome)
        let items = chrome.items.filter { $0.id != inserted.id }
        var session = try copySession(try config(copy: items, app: nil), width: rowWidth(of: items))
        let index = session.items.count
        #expect(session.insert(inserted, at: index) == .refused(.barFull))
    }

    /// Input: the same group carrying an app no preset belongs to, and the same insert. Expected: refused
    /// with barFull, and the reset control of the group titled "Clear Group". Why: an app with no built-in
    /// view has nothing to copy, so the group is an ordinary group and keeps the rules of an ordinary group.
    @Test("a group of an app with no preset is plain")
    func aGroupOfAnAppWithNoPresetIsPlain() throws {
        let chrome = try chromePreset()
        let inserted = try presetItem("app.chrome.new-window", in: chrome)
        let items = chrome.items.filter { $0.id != inserted.id }
        let document = try config(copy: items, app: unknownBundleID)
        var session = try copySession(document, width: rowWidth(of: items))
        let index = session.items.count
        #expect(session.insert(inserted, at: index) == .refused(.barFull))
        #expect(GroupControls(session: session, isReadOnly: false).resetTitle == "Clear Group")
    }

    /// Input: a copy of Chrome holding every preset item at the width its compact row needs, and its plain
    /// twin at the same width. Expected: the copy drops nothing and the twin drops items. Why: the bar draws
    /// the copy compact there, where every item fits, and the twin draws its own full row, which does not.
    @Test("the dropped count reads the compact row a copy draws")
    func droppedCountReadsTheCompactRow() throws {
        let chrome = try chromePreset()
        let width = compactWidth(of: chrome)
        let copy = try copySession(try config(copy: chrome.items, app: chromeBundleID), width: width)
        #expect(copy.droppedCount == 0, "the compact row fits the bar exactly")
        let twin = try copySession(try config(copy: chrome.items, app: nil), width: width)
        #expect(twin.droppedCount > 0, "the full row of a plain group does not fit there")
    }

    /// Input: the same copy and twin at the compact width, and a drop at the middle of the first, the fifth
    /// and the last drawn item, one point right of each middle. Expected: the copy answers the index of the
    /// item plus one every time, and the twin answers fewer than the preset holds at the last x. Why:
    /// the drop lands on the frames the bar draws, and the bar draws every compact frame there, while the
    /// twin has already dropped the items its own full row does not fit.
    @Test("the drop index follows the compact frames a copy draws")
    func dropIndexFollowsTheCompactFrames() throws {
        let chrome = try chromePreset()
        let width = compactWidth(of: chrome)
        let placements = compactPlacements(of: chrome, width: width)
        let copy = try copySession(try config(copy: chrome.items, app: chromeBundleID), width: width)
        let twin = try copySession(try config(copy: chrome.items, app: nil), width: width)
        for index in [0, 4, chrome.items.count - 1] {
            let placed = try #require(placements.first { $0.index == index }, "item \(index) is drawn")
            let pointX = placed.x + placed.width / 2 + 1
            #expect(copy.dropIndex(atX: pointX) == index + 1, "at the item \(index)")
        }
        let last = try #require(placements.last, "the compact row places an item")
        let pointX = last.x + last.width / 2 + 1
        #expect(twin.dropIndex(atX: pointX) < chrome.items.count, "the twin drops items at that point")
    }

    /// Input: the same copy and twin at the compact width, and a swap aimed at the middle of the placement
    /// of the last item and of the first. Expected: the copy answers "app.chrome.new-window" and
    /// "app.chrome.back", and the twin answers nil for the last. Why: a tile takes the place of a drawn
    /// button, and the last button of the copy is drawn compact where the twin has already dropped it.
    @Test("the swap target follows the compact frames a copy draws")
    func swapTargetFollowsTheCompactFrames() throws {
        let chrome = try chromePreset()
        let width = compactWidth(of: chrome)
        let placements = compactPlacements(of: chrome, width: width)
        let copy = try copySession(try config(copy: chrome.items, app: chromeBundleID), width: width)
        let twin = try copySession(try config(copy: chrome.items, app: nil), width: width)
        let last = try #require(placements.first { $0.index == chrome.items.count - 1 })
        let first = try #require(placements.first { $0.index == 0 })
        #expect(copy.swapTargetID(atX: last.x + last.width / 2) == "app.chrome.new-window")
        #expect(copy.swapTargetID(atX: first.x + first.width / 2) == "app.chrome.back")
        #expect(twin.swapTargetID(atX: last.x + last.width / 2) == nil, "the twin drops that item")
    }

    /// Input: the copy of Chrome holding every preset item at the compact width, and then at a width 140
    /// points narrower. Expected: no displayed row is dimmed at the compact width, and at the narrower one
    /// the dimmed rows are as many as the compact layout drops there. Why: the Functions list marks what
    /// the bar draws nowhere, and the bar draws the compact row of a copy.
    @Test("the displayed rows mark only what the compact row drops")
    func displayedRowsMarkOnlyWhatTheCompactRowDrops() throws {
        let chrome = try chromePreset()
        let wide = compactWidth(of: chrome)
        let narrow = wide - 140
        let roomy = try copySession(try config(copy: chrome.items, app: chromeBundleID), width: wide)
        let dimmed = FunctionsListModel(session: roomy).displayed.filter(\.isDimmed)
        #expect(dimmed.isEmpty, "the compact row fits the bar exactly")
        let dropped = compactDropped(of: chrome, width: narrow)
        try #require(dropped > 0, "the narrower row drops something")
        try #require(dropped < chrome.items.count, "and still draws most of it")
        let cramped = try copySession(try config(copy: chrome.items, app: chromeBundleID), width: narrow)
        #expect(
            FunctionsListModel(session: cramped).displayed.filter(\.isDimmed).count == dropped,
            "the marks are the compact layout's own")
    }

    /// Input: a session on the plain notes group of a config whose copy holds a builder "Go" button of 60
    /// points and every Chrome item, on a bar as wide as its own full row needs, and "Go" replaced by
    /// "GitHub", which needs 82 points. Expected: applied, and the copy's "button-go" holds 82 points.
    /// Why: a refit is kept when no group stops drawing an item it draws now, and the wider button only
    /// pushes the copy out of its full row, so the copy is drawn compact, where every item still fits.
    @Test("a button edit judges a copy by its own drawn row")
    func aButtonEditJudgesACopyByItsOwnDrawnRow() throws {
        let chrome = try chromePreset()
        let items = [try goButton()] + chrome.items
        var session = try notesSession(
            try config(copy: items, app: chromeBundleID), width: rowWidth(of: items))
        let replacement = try gitHubButton()
        let outcome = session.replaceButton("button-go", with: replacement, width: builderMeasure())
        #expect(outcome == .applied)
        let copy = try #require(session.resultingConfig.items(for: try groupID(copyID)))
        #expect(copy.first?.explicitWidth == .fixed(82), "the refit is kept, drawn compact")
    }

    /// Input: a copy of Chrome holding every preset item at the width its full row needs, with
    /// "app.chrome.reload" removed. Expected: the three spacer entries first, then that button, and it also
    /// sits in Hidden, with no id offered twice. Why: a copy offers the buttons of its app it does not hold,
    /// the removed one first, and a kept item is never offered twice.
    @Test("a removed app button is offered first and also hidden without a duplicate")
    func aRemovedAppButtonIsOfferedFirstAndAlsoHiddenWithoutDuplicates() throws {
        let chrome = try chromePreset()
        var session = try copySession(
            try config(copy: chrome.items, app: chromeBundleID), width: rowWidth(of: chrome.items))
        #expect(session.remove("app.chrome.reload") == .applied)
        let inventory = session.inventory
        let ids = inventory.map(\.id)
        #expect(inventory.prefix(3).allSatisfy { $0.kind == .spacer }, "the three spacer entries come first")
        #expect(ids.count == Set(ids).count, "no id is offered twice")
        #expect(ids.dropFirst(3).first == "app.chrome.reload", "the removed button is offered first")
        #expect(session.resultingConfig.unused.contains { $0.id == "app.chrome.reload" })
    }

    /// Input: the same copy with "app.chrome.history" removed first and then "app.chrome.back". Expected:
    /// the fourth and fifth entries are "app.chrome.back" and "app.chrome.history". Why: the leftovers of a
    /// copy are the buttons of its preset in preset order, and not in the order they were taken off.
    @Test("the leftovers come in preset order, not in removal order")
    func leftoversComeInPresetOrderNotRemovalOrder() throws {
        let chrome = try chromePreset()
        var session = try copySession(
            try config(copy: chrome.items, app: chromeBundleID), width: rowWidth(of: chrome.items))
        #expect(session.remove("app.chrome.history") == .applied)
        #expect(session.remove("app.chrome.back") == .applied)
        let offered = session.inventory.map(\.id).dropFirst(3)
        #expect(Array(offered.prefix(2)) == ["app.chrome.back", "app.chrome.history"])
    }

    /// Input: the same copy with the spacer "app.chrome.gap1" removed. Expected: exactly three entries of
    /// the inventory are spacers and none of them is "app.chrome.gap1". Why: a spacer is a gap of the
    /// built-in view and never a tile of its own, and the popup offers the three fixed spacer entries only.
    @Test("a removed spacer is never a leftover")
    func aRemovedSpacerIsNeverALeftover() throws {
        let chrome = try chromePreset()
        var session = try copySession(
            try config(copy: chrome.items, app: chromeBundleID), width: rowWidth(of: chrome.items))
        #expect(session.remove("app.chrome.gap1") == .applied)
        let inventory = session.inventory
        #expect(inventory.filter { $0.kind == .spacer }.count == 3, "only the three spacer entries")
        #expect(!inventory.contains { $0.id == "app.chrome.gap1" }, "a preset spacer is no tile")
    }

    /// Input: a copy of Chrome with a custom button "kept-one" in Hidden and the Herdr tile of Split Right
    /// in front, and "app.chrome.back" removed from the copy. Expected: that button first among the tiles
    /// after the spacers, "kept-one" after it, the app command tile last, and every id once. Why: the tiles
    /// of a copy are the spacers, then the buttons of its app it does not hold, then what the popup offered
    /// before, and last the tiles of the app in front.
    @Test("the order is spacers, leftovers, other offers, app command tiles")
    func theOrderIsSpacersLeftoversOtherOffersAppCommandTiles() throws {
        let chrome = try chromePreset()
        let document = try config(
            copy: chrome.items, app: chromeBundleID, unused: [customButton(id: "kept-one")])
        let width = rowWidth(of: chrome.items)
        var session = try copySession(document, width: width, appCommandOffers: [splitRight()])
        #expect(session.remove("app.chrome.back") == .applied)
        let ids = session.inventory.map(\.id)
        #expect(ids.count == Set(ids).count, "no id is offered twice")
        let removed = try #require(ids.firstIndex(of: "app.chrome.back"))
        let kept = try #require(ids.firstIndex(of: "kept-one"))
        #expect(removed == 3, "the removed button is the first tile after the spacers")
        #expect(kept > removed, "the other offers follow the leftovers")
        #expect(ids.last == "app.herdr.split-right", "the app in front is offered last")
    }

    /// Input: a copy of Chrome holding every preset item but "app.chrome.back", a leftover of that copy,
    /// and an app command tile of the app in front with the same id. Expected: the id is offered once,
    /// and the offer is the preset's own button, not the tile. Why: an id offered twice is one the bar
    /// cannot tell apart, so a tile whose id a leftover holds is left out, and the leftover is offered.
    @Test("an app command tile with the id of a leftover is offered no second time")
    func anAppCommandTileWithALeftoverIDIsOfferedNoSecondTime() throws {
        let chrome = try chromePreset()
        let back = try presetItem("app.chrome.back", in: chrome)
        let items = chrome.items.filter { $0.id != back.id }
        let tile = BarItem(id: back.id, kind: .button(.appCommand(button: back.id)))
        let document = try config(copy: items, app: chromeBundleID)
        let session = try copySession(document, width: rowWidth(of: items), appCommandOffers: [tile])
        let offers = session.inventory.filter { $0.id == back.id }
        #expect(offers == [back], "the leftover is the one offered, once")
    }

    /// Input: a session on the plain notes group of a config whose other group is a copy of Chrome without
    /// "app.chrome.back", and of the same config with that group carrying no app. Expected: the same
    /// inventory. Why: the copy of a group offers its own app's leftovers on its own group and reaches no
    /// other group, so the tiles of a plain group are the tiles they were.
    @Test("a plain group's offers are unchanged by a copy in the config")
    func aPlainGroupsOffersAreUnchangedByACopyInTheConfig() throws {
        let chrome = try chromePreset()
        let items = chrome.items.filter { $0.id != "app.chrome.back" }
        let width = rowWidth(of: items)
        let withCopy = try notesSession(try config(copy: items, app: chromeBundleID), width: width)
        let plain = try notesSession(try config(copy: items, app: nil), width: width)
        #expect(withCopy.inventory == plain.inventory, "the copy's leftover reaches no other group")
    }

    /// Input: a copy of Chrome holding a custom button "kept-custom", "app.chrome.back" and
    /// "app.chrome.reload", and "app.chrome.history" in Hidden from an earlier removal, at the width
    /// the preset's full row needs. Expected: applied, the items are the items the preset's view shows at
    /// that width, "kept-custom" is in Hidden, no fitted id is in Hidden, and the notes group is as it was.
    /// Why: a reset of a copy puts the app's view back at the width of the bar, a fitted button it puts
    /// back leaves Hidden, and only the user's own items, and the app's buttons the user changed, go to
    /// Hidden.
    @Test("a reset puts the fitted preset back and keeps the custom items hidden")
    func resetPutsTheFittedPresetBackAndKeepsCustomItemsHidden() throws {
        let chrome = try chromePreset()
        let width = rowWidth(of: chrome.items)
        let items = [
            customButton(id: "kept-custom"), try presetItem("app.chrome.back", in: chrome),
            try presetItem("app.chrome.reload", in: chrome)
        ]
        let history = try presetItem("app.chrome.history", in: chrome)
        let document = try config(copy: items, app: chromeBundleID, unused: [history])
        try #require(document.unused.contains { $0.id == history.id }, "Hidden holds the removed button")
        let fitted = AppCopy.fittedItems(of: chrome, width: width)
        let fittedIDs = Set(fitted.map(\.id))
        try #require(fittedIDs.contains(history.id), "the view at that width holds the button in Hidden")
        var session = try copySession(document, width: width)
        #expect(session.resetOrClear() == .applied)
        #expect(session.items.map(\.id) == fitted.map(\.id), "the view of the app at that width is back")
        #expect(session.resultingConfig.unused.contains { $0.id == "kept-custom" })
        #expect(!session.resultingConfig.unused.contains { fittedIDs.contains($0.id) })
        #expect(session.resultingConfig.items(for: try groupID(notesID)) == [customButton()])
    }

    /// Input: the copy of Chrome holding every preset item, at one point less than the width its compact
    /// row needs, and a reset of it. Expected: applied, the items are the first page of the app's view at
    /// that width, which is fewer items than the preset holds, and no unchanged button of the app is kept
    /// in Hidden: "New Window", past that page, is offered once as a tile, and the drawn row of the page
    /// fits the bar. Why: a copy holds what the built-in view shows, and a view of that width shows its
    /// first page only, so a button past the page is one the app still offers and not one the user removed.
    @Test("a reset at a narrow width restores only the first page")
    func resetAtANarrowWidthRestoresOnlyTheFirstPage() throws {
        let chrome = try chromePreset()
        let width = compactWidth(of: chrome) - 1
        var session = try copySession(try config(copy: chrome.items, app: chromeBundleID), width: width)
        let fitted = AppCopy.fittedItems(of: chrome, width: width)
        let presetIDs = Set(chrome.items.map(\.id))
        let newWindow = try presetItem("app.chrome.new-window", in: chrome)
        try #require(fitted.count < chrome.items.count, "the view of that width is a first page")
        try #require(!fitted.contains { $0.id == newWindow.id }, "New Window is past that first page")
        #expect(session.resetOrClear() == .applied)
        #expect(session.items.map(\.id) == fitted.map(\.id))
        let hidden = session.resultingConfig.unused
        #expect(
            !hidden.contains { presetIDs.contains($0.id) },
            "no unchanged button of the app is kept in Hidden")
        let offers = session.inventory.filter { $0.id == newWindow.id }
        #expect(offers == [newWindow], "New Window is offered once, as a tile")
        #expect(session.droppedCount == 0, "the drawn row of a first page fits the bar")
    }

    /// Input: a session on the plain twin of the copy, an ordinary user group that carries no app, holding
    /// a custom button "kept-custom" and a Chrome button, and a reset of it. Expected: applied, the group
    /// holds nothing and the custom button "kept-custom" is in Hidden. Why: a group that is no copy is an
    /// ordinary user group, and clearing one empties it as it always did.
    @Test("clearing a plain user group still empties it")
    func clearingAPlainUserGroupStillEmptiesIt() throws {
        let chrome = try chromePreset()
        let items = [customButton(id: "kept-custom"), try presetItem("app.chrome.back", in: chrome)]
        var session = try copySession(try config(copy: items, app: nil), width: rowWidth(of: chrome.items))
        #expect(session.resetOrClear() == .applied)
        #expect(session.items.isEmpty, "an ordinary user group is emptied")
        #expect(session.resultingConfig.unused.contains { $0.id == "kept-custom" })
    }

    /// Input: the reset title of a session on the copy, on its plain twin, and on the prebuilt function-key
    /// group. Expected: "Reset Group" for the copy, "Clear Group" for the twin and "Reset Group" for the
    /// prebuilt group. Why: a copy is put back to the view of its app, which is a reset and not a clear,
    /// while an ordinary user group is emptied.
    @Test("the reset title of a copy is Reset Group")
    func theResetTitleOfACopyIsResetGroup() throws {
        let chrome = try chromePreset()
        let width = rowWidth(of: chrome.items)
        let copy = try copySession(try config(copy: chrome.items, app: chromeBundleID), width: width)
        #expect(GroupControls(session: copy, isReadOnly: false).resetTitle == "Reset Group")
        let twin = try copySession(try config(copy: chrome.items, app: nil), width: width)
        #expect(GroupControls(session: twin, isReadOnly: false).resetTitle == "Clear Group")
        let prebuilt = try EditFixtures.session(
            EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items),
            width: EditFixtures.fullFunctionKeysWidth)
        #expect(GroupControls(session: prebuilt, isReadOnly: false).resetTitle == "Reset Group")
    }
}

/// What the reset of a copy keeps in Hidden: a preset button of another app that the copy holds, and a preset
/// button of the copy's own app that the user resized. Kept apart from
/// `EditSessionAppCopyTests`, whose body would otherwise exceed the SwiftLint length limit.
@Suite("The keep step of a copy's reset")
struct EditSessionAppCopyKeepTests {
    /// Input: the copy of Chrome holding every Chrome preset item and one Safari preset button, which the
    /// copy adds, at one point less than the width its compact row needs, then a reset. Expected: applied,
    /// and the Safari button is in Hidden. Why: a preset button of another app is not one of the copy's own,
    /// so a narrow reset keeps it in Hidden as it keeps any item the user added, and does not drop it.
    @Test("a preset button of another app that a copy holds waits in Hidden on a narrow reset")
    func aPresetButtonOfAnotherAppWaitsInHiddenOnANarrowReset() throws {
        let chrome = try chromePreset()
        let safari = try #require(AppPresets.preset(for: "com.apple.Safari"))
        let foreign = try #require(safari.items.first(where: AppCopy.isPresetButton))
        let width = compactWidth(of: chrome) - 1
        var session = try copySession(
            try config(copy: chrome.items + [foreign], app: chromeBundleID), width: width)
        #expect(session.resetOrClear() == .applied)
        #expect(
            session.resultingConfig.unused.contains { $0.id == foreign.id },
            "the added Safari button waits in Hidden")
    }

    /// Input: the copy of Chrome holding every Chrome preset item, with "app.chrome.reload" resized to three
    /// units, on the first page at the full width of the row, then a reset at that width. Expected: applied,
    /// and the resized Reload is in Hidden. Why: a width the user set is a change to one of the app's own
    /// buttons, and a reset keeps a changed item in Hidden, as removing it and a prebuilt reset do.
    @Test("a resized preset button of a copy waits in Hidden on a reset")
    func aResizedPresetButtonOfACopyWaitsInHiddenOnAReset() throws {
        let chrome = try chromePreset()
        let reload = try presetItem("app.chrome.reload", in: chrome)
        let resized = BarItem(
            id: reload.id, kind: reload.kind, title: reload.title, symbol: reload.symbol,
            width: .fixed(WidthUnits.width(units: 3)))
        var items = chrome.items
        items[try #require(items.firstIndex { $0.id == reload.id })] = resized
        let width = rowWidth(of: chrome.items)
        try #require(
            AppCopy.fittedItems(of: chrome, width: width).contains { $0.id == reload.id },
            "Reload is on the first page")
        var session = try copySession(try config(copy: items, app: chromeBundleID), width: width)
        #expect(session.resetOrClear() == .applied)
        #expect(
            session.resultingConfig.unused.contains { $0.id == reload.id },
            "the resized Reload waits in Hidden")
    }
}
