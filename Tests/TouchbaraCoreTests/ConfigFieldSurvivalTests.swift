import CoreGraphics
import Testing

@testable import TouchbaraCore

/// No field of a config file is lost when Edit Bar saves. The document a running config becomes after a
/// save is made by `adopting`, and every field of it is pinned here: the height, the appearance, the
/// groups, the unused items, the integrations, the six bar fields beside the height (mainView,
/// secondaryGroup, appMainViews, appViewsTakeOver, returnSeconds and returnClicks) and the kept keys.
@Suite("No config field is dropped by an Edit Bar save")
struct ConfigFieldSurvivalTests {
    /// The height of the running config in the adopting tests. It is not the fixture's 52, so a result that
    /// took the height from the saved document shows up.
    private static let runningHeight: CGFloat = 36

    /// The width of every edit session below, wide enough that no item is dropped, so an insert or a move is
    /// applied rather than refused for a full bar. The function-keys group of the fixture holds 14 buttons of
    /// 60 points: 840 of buttons, 232 for the 148 point group switch and its 14 gaps, and 28 for the two 14
    /// point insets are 1100 of the 1200. With one item inserted the row is 1166, still inside.
    private static let editWidth: CGFloat = 1200

    /// The id of the custom item on the function-keys group, the one the remove test takes off it.
    private static let customItemID = "custom-lock"

    /// The custom item of the function-keys group: a keystroke button that no prebuilt group holds, so an
    /// edit of it is kept in `unused` (EditRules.isKept). It is 60 points wide, the width of a default
    /// button, so the row fits `editWidth`.
    private static let customItem = BarItem(
        id: Self.customItemID, kind: .button(.keystroke(keyCode: 100, modifiers: [])), title: "Lock",
        symbol: "lock", width: .fixed(60))

    /// The custom item already in `unused`, which no edit below removes or puts back.
    private static let unusedItem = EditFixtures.button("custom-notes", width: 70, title: "Notes")

    /// The item the insert test puts on the shown group, at the width of a default button so the row fits.
    private static let insertedItem = EditFixtures.button("custom-inserted", width: 60, title: "Inserted")

    /// The items the `setItems` test puts on the function-keys group: a spacer and one button, so the group
    /// holds neither the prebuilt items nor its own custom item.
    private static let replacementItems: [BarItem] = [
        EditFixtures.spacer("gap"), EditFixtures.button("home", width: 60)
    ]

    /// The function-keys group with the custom item at the end: the prebuilt items and one item that no
    /// prebuilt group holds.
    private static let functionKeysGroup = BarGroup(
        id: PrebuiltGroups.functionKeys.id, name: PrebuiltGroups.functionKeys.name,
        symbol: PrebuiltGroups.functionKeys.symbol,
        items: PrebuiltGroups.functionKeys.items + [Self.customItem])

    /// The appearance of the fixture: glass with a tint, a classic colour and an opacity that are not the
    /// defaults, and labels off. Every value is inside the range the file allows, so none is warned about.
    private static let fixtureAppearance = Appearance(
        style: .glass, classicColor: HexColor(red: 12, green: 34, blue: 56), classicOpacity: 0.8,
        glassTint: HexColor(red: 200, green: 30, blue: 90), labels: false)

    /// One unknown key in each of the five sections a kept key sits in.
    private static let fixtureKept = KeptKeys(
        topLevel: ["note": .string("kept as read")], bar: ["shadow": .bool(true)],
        appearance: ["gloss": .number(3)], classic: ["hue": .string("#123456")],
        glass: ["wash": .array([.number(1), .number(2)])])

    /// The names of those five sections, as the reader sorts the warnings of a read by field.
    private static let keptKeyFields: [String] = [
        "appearance.classic.hue", "appearance.glass.wash", "appearance.gloss", "bar.shadow", "note"
    ]

    /// The two app views of the fixture, each keyed by the bundle id of the app.
    private static let fixtureAppViews: [String: String] = [
        "com.apple.Safari": "web", "com.apple.Terminal": "shell"
    ]

    /// The one integrations member of the fixture.
    private static let fixtureIntegrations: [String: JSONValue] = ["token": .string("abc-123")]

    /// The fixture every test starts from, with every field set to a value that is not its default and that
    /// the file allows: the height 52, a glass appearance, the two prebuilt groups with one custom item on
    /// the first, one unused custom item, one integrations member, and the six bar fields at their own
    /// values. The five unknown kept keys are the only keys of this file the reader names, as it names
    /// every kept key.
    static let fullDocument = ConfigDocument(
        barHeight: 52, appearance: Self.fixtureAppearance,
        groups: [Self.functionKeysGroup, PrebuiltGroups.mediaKeys], unused: [Self.unusedItem],
        integrations: Self.fixtureIntegrations, mainView: PrebuiltGroups.mediaKeys.id,
        secondaryGroup: PrebuiltGroups.functionKeys.id, appMainViews: Self.fixtureAppViews,
        appViewsTakeOver: false, returnSeconds: 30,
        returnClicks: .timer, kept: Self.fixtureKept)

    /// `document` with `height` in place of its own bar height. A document with another height is made by
    /// the init, the only way to set one, since `barHeight` has no setter outside ConfigDocument. Every
    /// field is passed on, which is the shape the drop has today: a field left out of a call is a field lost.
    private static func rebuild(_ document: ConfigDocument, atHeight height: CGFloat) -> ConfigDocument {
        ConfigDocument(
            barHeight: height, appearance: document.appearance, groups: document.groups,
            unused: document.unused, integrations: document.integrations,
            mainView: document.mainView, secondaryGroup: document.secondaryGroup,
            appMainViews: document.appMainViews,
            appViewsTakeOver: document.appViewsTakeOver, returnSeconds: document.returnSeconds,
            returnClicks: document.returnClicks, kept: document.kept)
    }

    /// Every field of `actual` against `expected`, one expectation per field, each with the name of the
    /// field it found wrong, so a failure says which field a rebuild dropped.
    static func expectEveryField(of actual: ConfigDocument, is expected: ConfigDocument) {
        expectEveryFieldExceptGroupsAndUnused(of: actual, is: expected)
        #expect(actual.groups == expected.groups, "groups")
        #expect(actual.unused == expected.unused, "unused")
    }

    /// Every field of `actual` against `expected` except `groups` and `unused`, which the edits below change
    /// on purpose. One expectation per field, each with the name of the field it found wrong.
    static func expectEveryFieldExceptGroupsAndUnused(
        of actual: ConfigDocument, is expected: ConfigDocument
    ) {
        #expect(actual.barHeight == expected.barHeight, "barHeight")
        #expect(actual.appearance == expected.appearance, "appearance")
        #expect(actual.integrations == expected.integrations, "integrations")
        #expect(actual.mainView == expected.mainView, "mainView")
        #expect(actual.secondaryGroup == expected.secondaryGroup, "secondaryGroup")
        #expect(actual.appMainViews == expected.appMainViews, "appMainViews")
        #expect(actual.appViewsTakeOver == expected.appViewsTakeOver, "appViewsTakeOver")
        #expect(actual.returnSeconds == expected.returnSeconds, "returnSeconds")
        #expect(actual.returnClicks == expected.returnClicks, "returnClicks")
        #expect(actual.kept == expected.kept, "kept")
    }

    /// Input: the fixture, written by `encoded()` and read back by the one reader. Expected: the document
    /// that comes back equals the fixture field by field, and the only warnings are the five the kept keys
    /// raise, one per section. Why: this is the guard for the tests below, so the fixture is a valid whole
    /// file and each of them means something. Every value here is one the file allows, so no value warns; a
    /// kept key is an unknown key, and the reader names each one again on every read, so those five
    /// names are the whole warning list rather than an empty one.
    @Test("the fixture itself writes and reads back with every field, and no warning but the kept keys")
    func fixtureWritesAndReadsBack() throws {
        let data = try Self.fullDocument.encoded()
        let parsed = try #require(WarningFixtures.parsedFile(data))
        Self.expectEveryField(of: parsed.config, is: Self.fullDocument)
        #expect(WarningFixtures.sortedFields(parsed.warnings) == Self.keptKeyFields, "the warnings")
    }

    /// Input: the fixture, and the function-keys group given two new items. Expected: every field but
    /// `groups` is unchanged, the shown group holds the new items, the media-keys group is as it was, and
    /// `unused` is as it was. Why: setting the items of one group is an edit of that group alone, so the
    /// rest of the file passes through it.
    @Test("setItems keeps every field but the group's items")
    func setItemsKeepsEveryFieldButTheGroupsItems() {
        let keys = PrebuiltGroups.functionKeys.id
        var document = Self.fullDocument
        document.setItems(Self.replacementItems, for: keys)
        Self.expectEveryFieldExceptGroupsAndUnused(of: document, is: Self.fullDocument)
        #expect(document.unused == Self.fullDocument.unused, "unused")
        #expect(document.items(for: keys) == Self.replacementItems, "the shown group")
        #expect(
            document.groups.first { $0.id == PrebuiltGroups.mediaKeys.id } == PrebuiltGroups.mediaKeys,
            "the media-keys group")
    }

    /// Input: a running config at 36 points that holds the defaults for every other field, and the fixture
    /// as the document Edit Bar saved. Expected: the result has the running height, 36, and every other
    /// field of the saved document. Why: the bar panel and the reservation were built with the running
    /// height at launch, so a save cannot change it. Edit Bar starts its session from the config file as it
    /// is now (`EditConfigEntry`, hand edits after launch included) and writes that file, so the saved
    /// document is what the file holds; the five new bar fields are not edited by Edit Bar, so they pass
    /// through it unchanged and the file is their truth, as it is for the appearance, the integrations and
    /// the kept keys.
    @Test("adopting takes the running bar height and every other field from the saved document")
    func adoptingTakesTheHeightFromRunningAndTheRestFromSaved() {
        let running = ConfigDocument(barHeight: Self.runningHeight, groups: PrebuiltGroups.all)
        let expected = Self.rebuild(Self.fullDocument, atHeight: Self.runningHeight)
        Self.expectEveryField(of: running.adopting(Self.fullDocument), is: expected)
    }

    /// Input: the fixture as the running config, and the fixture with the five bar fields at their defaults
    /// as the saved document. Expected: the result holds the five defaults, nil, an empty object, true, 5
    /// and `1`, and every other field of the saved document. Why: the saved side wins for every field but
    /// the height, so the file is the truth for the five bar fields too, and a running value the file does
    /// not hold must not come back.
    @Test("adopting a saved document with defaults for the five bar fields gives those defaults")
    func adoptingTheSavedDefaultsWins() {
        var saved = Self.fullDocument
        saved.mainView = nil
        saved.appMainViews = [:]
        saved.appViewsTakeOver = ConfigDocument.defaultAppViewsTakeOver
        saved.returnSeconds = ConfigDocument.defaultReturnSeconds
        saved.returnClicks = ConfigDocument.defaultReturnClicks
        let merged = Self.fullDocument.adopting(saved)
        #expect(merged.mainView == nil, "mainView is the saved nil")
        #expect(merged.appMainViews.isEmpty, "appMainViews is the saved empty object")
        #expect(merged.appViewsTakeOver == true, "appViewsTakeOver is the saved true")
        #expect(merged.returnSeconds == 5, "returnSeconds is the saved 5")
        #expect(merged.returnClicks == ReturnClicks.one, "returnClicks is the saved 1")
        Self.expectEveryField(of: merged, is: saved)
    }

    /// Input: the running config of the first adopting test and the fixture as the saved document, adopted
    /// once and then twice. Expected: adopting twice gives the same document as adopting once. Why: the
    /// result of one adoption is a document the next adoption can take, so the merge has to be a fixed
    /// point; a result that carried a stale field would write another value on every save.
    @Test("adopting twice with the same document changes nothing")
    func adoptingTwiceChangesNothing() {
        let running = ConfigDocument(barHeight: Self.runningHeight, groups: PrebuiltGroups.all)
        let once = running.adopting(Self.fullDocument)
        #expect(once.adopting(Self.fullDocument) == once, "the second adoption")
    }

    /// Input: a session on the fixture at 1200 points, which removes the custom item of the shown group.
    /// Expected: the edit is applied, every field but `groups` and `unused` is the fixture's, and `unused`
    /// holds the item that was there and the one just removed. Why: an edit touches the groups and the
    /// unused items it changes only, so the rest of the file passes through the draft, and a removed custom
    /// item is kept for later (EditRules.isKept).
    @Test("remove keeps every field but groups and unused")
    func removeKeepsEveryFieldButGroupsAndUnused() throws {
        var session = try EditFixtures.session(Self.fullDocument, width: Self.editWidth)
        #expect(session.remove(Self.customItemID) == .applied, "the edit was applied")
        Self.expectEveryFieldExceptGroupsAndUnused(of: session.resultingConfig, is: Self.fullDocument)
        let kept = session.resultingConfig.unused.map { (item: BarItem) in item.id }
        #expect(kept == [Self.unusedItem.id, Self.customItemID], "unused")
    }

    /// Input: a session on the fixture at 1200 points, which inserts one new button at the front of the
    /// shown group. Expected: the edit is applied, every field but `groups` and `unused` is the fixture's,
    /// `unused` is untouched, and the new item is first on the group. Why: an insert changes the shown group
    /// and drops only copies of the item it inserted, so nothing else of the file moves.
    @Test("insert keeps every field but groups and unused")
    func insertKeepsEveryFieldButGroupsAndUnused() throws {
        var session = try EditFixtures.session(Self.fullDocument, width: Self.editWidth)
        #expect(session.insert(Self.insertedItem, at: 0) == .applied, "the edit was applied")
        Self.expectEveryFieldExceptGroupsAndUnused(of: session.resultingConfig, is: Self.fullDocument)
        #expect(session.resultingConfig.unused == Self.fullDocument.unused, "unused")
        #expect(session.items.first == Self.insertedItem, "the inserted item")
    }

    /// Input: a session on the fixture at 1200 points, which moves the first item to index 3 of the shown
    /// group. Expected: the edit is applied, every field but `groups` and `unused` is the fixture's, and the
    /// moved item sits at index 3. Why: a move reorders one group, so the rest of the file passes through it.
    @Test("move keeps every field but groups and unused")
    func moveKeepsEveryFieldButGroupsAndUnused() throws {
        var session = try EditFixtures.session(Self.fullDocument, width: Self.editWidth)
        #expect(session.move("esc", to: 3) == .applied, "the edit was applied")
        Self.expectEveryFieldExceptGroupsAndUnused(of: session.resultingConfig, is: Self.fullDocument)
        let order = Array(session.items.map { (item: BarItem) in item.id }.prefix(4))
        #expect(order == ["f1", "f2", "f3", "esc"], "the shown group")
    }

    /// Input: a session on the fixture at 1200 points, which resets the shown group. Expected: the edit is
    /// applied, every field but `groups` and `unused` is the fixture's, and the function-keys group holds
    /// its prebuilt items again. Why: a reset restores one group, so the rest of the file passes through it.
    @Test("reset keeps every field but groups and unused")
    func resetKeepsEveryFieldButGroupsAndUnused() throws {
        var session = try EditFixtures.session(Self.fullDocument, width: Self.editWidth)
        #expect(session.reset(PrebuiltGroups.functionKeys.id) == .applied, "the edit was applied")
        Self.expectEveryFieldExceptGroupsAndUnused(of: session.resultingConfig, is: Self.fullDocument)
        #expect(session.items == PrebuiltGroups.functionKeys.items, "the prebuilt items")
    }

    /// Input: a session on the fixture that removes the custom item, and a running config that is the
    /// fixture at 36 points, which adopts the document the session would save. Expected: the result has the
    /// height 36 and every other field but the groups and the unused items equal to the fixture's, and the
    /// groups and the unused items come from the session. Why: this is the path a save takes, the draft is
    /// what the file holds and the bar keeps the height it launched with, so a field left out of the merge
    /// is lost for good.
    @Test("a whole Edit Bar round trip keeps every field")
    func wholeEditBarRoundTripKeepsEveryField() throws {
        var session = try EditFixtures.session(Self.fullDocument, width: Self.editWidth)
        #expect(session.remove(Self.customItemID) == .applied, "the edit was applied")
        let running = Self.rebuild(Self.fullDocument, atHeight: Self.runningHeight)
        let merged = running.adopting(session.resultingConfig)
        Self.expectEveryFieldExceptGroupsAndUnused(of: merged, is: running)
        #expect(merged.groups == session.resultingConfig.groups, "the edited groups")
        #expect(merged.unused == session.resultingConfig.unused, "the edited unused items")
    }
}
