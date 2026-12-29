import CoreGraphics
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// A tile dropped on the bar is refused when its button works only with its app in front and the group it lands on is
/// a group the bar shows with no app in front. Every other drop keeps the insert rule's result.
/// The buttons come from the presets, so their ids are the presets' own.
@Suite("Edit tile drop: a button that works only with its app in front is refused on a chosen group")
struct EditTileDropTests {
    /// A bar of `width` points with the function-keys group holding `items`, the media-keys group beside it, and
    /// `unused` in the Hidden list where a tile is dragged from. `shown` is the group on the bar, and `mainView`,
    /// `secondary` and `holding` are the groups the config chooses for a use with no app in front. Without `holding`
    /// the config keeps its default, which is the function-keys group for holding fn.
    private static func session(
        shown: GroupID, mainView: GroupID, secondary: GroupID? = nil, holding: GroupID? = nil,
        items: [BarItem] = [], unused: [BarItem] = [], width: CGFloat = 1000
    ) throws -> EditSession {
        let functionKeys = BarGroup(
            id: PrebuiltGroups.functionKeys.id, name: PrebuiltGroups.functionKeys.name, items: items)
        var config = ConfigDocument(
            barHeight: 30, groups: [functionKeys, PrebuiltGroups.mediaKeys], unused: unused)
        config.mainView = mainView
        config.secondaryGroup = secondary
        if let holding {
            config.fnHold = .group(holding)
        }
        return try #require(EditSession(config: config, layer: shown, barWidth: width))
    }

    /// A 100 point key button under `id`, pressing key code 0 as a button of a group does.
    private static func button(_ id: String, width: CGFloat = 100) -> BarItem {
        BarItem(id: id, kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(width))
    }

    /// The first key button of the preset of `bundleID`, which works only with that app in front, read from the
    /// preset. It keeps its own id and kind, and takes `width` when one is given, so a test can fill a bar with it.
    private static func appKey(of bundleID: String, width: CGFloat? = nil) throws -> BarItem {
        let preset = try #require(AppPresets.preset(for: bundleID))
        let item = try #require(preset.items.first { AppCopy.pressTarget(for: $0) != nil })
        guard let width else { return item }
        return BarItem(id: item.id, kind: item.kind, width: .fixed(width))
    }

    /// The position of `item` among the tiles the popup offers for `session`.
    private static func entry(of item: BarItem, in session: EditSession) throws -> Int {
        try #require(session.inventory.firstIndex { $0.id == item.id })
    }

    /// The front-only refusal in `result`, or nil for any other result.
    private static func frontOnly(_ result: EditTileDrop) -> FrontOnlyDrop? {
        if case .frontOnly(let drop) = result {
            return drop
        }
        return nil
    }

    /// True when `result` is a drop the insert rule placed.
    private static func isPlaced(_ result: EditTileDrop) -> Bool {
        if case .result(.placed) = result {
            return true
        }
        return false
    }

    // Input: Chrome's key dropped from the Hidden list onto the function-keys group, which is shown and which the
    // config chooses as the Default Group. Expected: a front-only refusal for the Default use, with the app Chrome and
    // the note "Not on the Default group: works only with Chrome in front". Why: the Default Group shows with no app in
    // front, so the key would sit where it cannot work.
    @Test("a front-only key dropped on the Default group is refused with the Default note")
    func frontOnlyKeyOnTheDefaultGroupIsRefused() throws {
        let key = try Self.appKey(of: "com.google.Chrome")
        let functionKeys = PrebuiltGroups.functionKeys.id
        let session = try Self.session(shown: functionKeys, mainView: functionKeys, unused: [key])
        let result = EditDropRule.tile(
            inventoryEntry: try Self.entry(of: key, in: session), in: session, toX: 500)
        let drop = try #require(Self.frontOnly(result))
        #expect(drop.use == .defaultGroup)
        #expect(drop.note == "Not on the Default group: works only with Chrome in front")
    }

    // Input: Safari's key dropped on the Default group, which is shown. Expected: the note names Safari. Why: the
    // note names the app the button works with, so a Safari key says Safari, not Chrome.
    @Test("the refusal names the app of the button")
    func theRefusalNamesTheAppOfTheButton() throws {
        let key = try Self.appKey(of: "com.apple.Safari")
        let functionKeys = PrebuiltGroups.functionKeys.id
        let session = try Self.session(shown: functionKeys, mainView: functionKeys, unused: [key])
        let result = EditDropRule.tile(
            inventoryEntry: try Self.entry(of: key, in: session), in: session, toX: 500)
        #expect(
            try #require(Self.frontOnly(result)).note
                == "Not on the Default group: works only with Safari in front")
    }

    // Input: Chrome's key dropped on the media-keys group, which is shown as the Secondary Group, with the
    // function-keys group as the Default. Expected: a front-only refusal for the Secondary use. Why: the Secondary
    // Group shows with no app in front too.
    @Test("a front-only key dropped on the Secondary group is refused with the Secondary note")
    func frontOnlyKeyOnTheSecondaryGroupIsRefused() throws {
        let key = try Self.appKey(of: "com.google.Chrome")
        let mediaKeys = PrebuiltGroups.mediaKeys.id
        let session = try Self.session(
            shown: mediaKeys, mainView: PrebuiltGroups.functionKeys.id, secondary: mediaKeys, unused: [key])
        let result = EditDropRule.tile(
            inventoryEntry: try Self.entry(of: key, in: session), in: session, toX: 500)
        let drop = try #require(Self.frontOnly(result))
        #expect(drop.use == .secondaryGroup)
        #expect(drop.note == "Not on the Secondary group: works only with Chrome in front")
    }

    // Input: Chrome's key dropped on the function-keys group, which is shown, while the config chooses the media-keys
    // group as the Default Group and as the holding fn group. Expected: the drop is placed. Why: only a group the
    // config chooses for a use with no app in front refuses a button that needs its app.
    @Test("a front-only key dropped on a group no use chooses is placed")
    func frontOnlyKeyOnAnUnchosenGroupIsPlaced() throws {
        let key = try Self.appKey(of: "com.google.Chrome")
        let session = try Self.session(
            shown: PrebuiltGroups.functionKeys.id, mainView: PrebuiltGroups.mediaKeys.id,
            holding: PrebuiltGroups.mediaKeys.id, unused: [key])
        let result = EditDropRule.tile(
            inventoryEntry: try Self.entry(of: key, in: session), in: session, toX: 500)
        #expect(Self.isPlaced(result))
    }

    // Input: Chrome's key dropped on the function-keys group, which holding fn shows by default, while the Default
    // Group is the media-keys group. Expected: a front-only refusal for the holding fn use, with the note "Not on the
    // Holding fn group: works only with Chrome in front". Why: holding fn shows its group with no app in front too.
    @Test("a front-only key dropped on the holding fn group is refused with the holding fn note")
    func frontOnlyKeyOnTheHoldingFnGroupIsRefused() throws {
        let key = try Self.appKey(of: "com.google.Chrome")
        let session = try Self.session(
            shown: PrebuiltGroups.functionKeys.id, mainView: PrebuiltGroups.mediaKeys.id, unused: [key])
        let drop = try #require(
            Self.frontOnly(
                EditDropRule.tile(inventoryEntry: try Self.entry(of: key, in: session), in: session, toX: 500)
            ))
        #expect(drop.use == .holdingFn)
        #expect(drop.note == "Not on the Holding fn group: works only with Chrome in front")
    }

    // Input: a plain media key, which needs no app, dropped on the Default group. Expected: the drop is placed.
    // Why: a button that works from anywhere may sit on a group shown with no app in front.
    @Test("a button that needs no app is placed on the Default group")
    func plainButtonOnTheDefaultGroupIsPlaced() throws {
        let functionKeys = PrebuiltGroups.functionKeys.id
        let plain = BarItem(
            id: "media-previous", kind: .button(.mediaKey(.previous)), symbol: "backward.fill")
        let session = try Self.session(shown: functionKeys, mainView: functionKeys, unused: [plain])
        let result = EditDropRule.tile(
            inventoryEntry: try Self.entry(of: plain, in: session), in: session, toX: 500)
        #expect(Self.isPlaced(result))
    }

    // Input: a 388 point bar with two 100 point buttons on the Default group, so it is full, and Chrome's key of 100
    // points in the Hidden list. A drop over the first button. Expected: the front-only refusal, not a swap, and the
    // insert rule alone would swap there. Why: the front-only refusal is checked before the swap, so a key that would
    // be refused is never placed over a button.
    @Test("a front-only key over a button on a full bar is refused, not swapped in")
    func frontOnlyKeyOverAButtonIsRefusedNotSwapped() throws {
        let functionKeys = PrebuiltGroups.functionKeys.id
        let key = try Self.appKey(of: "com.google.Chrome", width: 100)
        let session = try Self.session(
            shown: functionKeys, mainView: functionKeys, items: [Self.button("a"), Self.button("b")],
            unused: [key], width: 388)
        let entry = try Self.entry(of: key, in: session)
        guard case .swapped = EditDropRule.insert(inventoryEntry: entry, in: session, toX: 50) else {
            Issue.record("the insert rule alone should swap the key over the first button")
            return
        }
        let drop = try #require(
            Self.frontOnly(EditDropRule.tile(inventoryEntry: entry, in: session, toX: 50)))
        #expect(drop.use == .defaultGroup)
    }

    // Input: a tile position past the tiles the popup offers. Expected: the insert rule's invalid place. Why: a tile
    // that names no offer names nothing to refuse, so the usual refusal answers it.
    @Test("a tile position the popup does not offer is refused as an invalid place")
    func unknownTilePositionIsRefusedAsInvalid() throws {
        let functionKeys = PrebuiltGroups.functionKeys.id
        let session = try Self.session(shown: functionKeys, mainView: functionKeys)
        let result = EditDropRule.tile(inventoryEntry: 999, in: session, toX: 500)
        #expect(result == .result(.refused(.invalidIndex)))
    }
}
