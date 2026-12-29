import Foundation
import Testing

@testable import TouchbaraCore

/// The app blocks of the Hidden list never offer a button the list already holds. A button is held when a group or
/// Hidden holds it, under any id, and a copy held in Hidden is drawn once under its app's heading as the copy itself.
@Suite("Hidden app blocks offer no button the list already holds")
struct HiddenAppHeldButtonTests {
    private static let herdr = InstalledAppEntry(
        name: "Herdr", path: "/Applications/Herdr.app", bundleID: "dev.herdr.app")
    private static let testApp = InstalledAppEntry(
        name: "Test App", path: "/Applications/Test App.app", bundleID: "dev.test.app")

    /// Every key answer is Herdr's shipped default, which keeps every button offered.
    private static func shipped(_: AppCommandRow) -> HerdrKeyAnswer {
        .shippedDefault
    }

    /// A Split Right button as a group holds it, under `id`.
    private static func splitRight(id: String, width: ItemWidth? = nil) -> BarItem {
        BarItem(
            id: id, kind: .button(.appCommand(button: "app.herdr.split-right")), title: "Split Right",
            width: width)
    }

    /// The Hidden list of the function-keys group, with `functionKeys` on it, `controls` on the other group and
    /// `unused` in Hidden, Herdr installed (or `installed`), the five Herdr rows offered (or `table`), `keyAnswer` for
    /// each row's key, and `query` as the search text.
    private static func list(
        functionKeys: [BarItem] = PrebuiltGroups.functionKeys.items,
        controls: [BarItem] = PrebuiltGroups.mediaKeys.items, unused: [BarItem] = [],
        installed: [InstalledAppEntry] = [herdr],
        table: [AppCommandRow] = AppCommandFixtures.offeredHerdrRows,
        keyAnswer: (AppCommandRow) -> HerdrKeyAnswer = Self.shipped,
        query: String = ""
    ) throws -> HiddenList {
        let config = EditFixtures.config(functionKeys: functionKeys, controls: controls, unused: unused)
        let session = try EditFixtures.session(config, width: 1200)
        return HiddenList(
            session: session, installed: installed, ownBundleID: nil, missingPaths: [],
            bundleIDOfApp: { _ in nil },
            appCommandTable: table, appCommandKeyAnswer: keyAnswer, query: query)
    }

    /// Input: a Split Right copy in Hidden under the id "custom-split", with Herdr installed and its five rows offered.
    /// Expected: the Herdr block lists the other four buttons in bar order with the copy in Split Right's place, and no
    /// row is a fresh offer of Split Right. Why: the copy is the held button, so the table does not offer a second one
    /// under the preset id, and Show places the copy the user already has.
    @Test("a copy held in Hidden under another id is drawn once, in its place, and is not offered again")
    func heldCopyUnderAnotherIDIsDrawnOnceAndNotOffered() throws {
        let list = try Self.list(unused: [Self.splitRight(id: "custom-split")])
        let herdrBlock = try #require(list.appBlocks.first)
        #expect(
            herdrBlock.rows.map(\.id)
                == [
                    "app.herdr.agents", "app.herdr.tabs", "app.herdr.sidebar", "custom-split",
                    "app.herdr.split-down"
                ])
        #expect(!herdrBlock.rows.contains { $0.source == .appCommand(id: "app.herdr.split-right") })
    }

    /// Input: a Split Right copy on the function-keys group under the id "custom-split", with Herdr installed and its
    /// five rows offered. Expected: the Herdr block has no Split Right row at all. Why: the group holds the button,
    /// so no row may offer it again, under the preset id or any other, since a second copy is refused.
    @Test("a button the shown group holds under another id is not offered")
    func buttonHeldOnTheShownGroupUnderAnotherIDIsNotOffered() throws {
        let list = try Self.list(
            functionKeys: PrebuiltGroups.functionKeys.items + [Self.splitRight(id: "custom-split")])
        let blockIDs = list.appBlocks.flatMap(\.rows).map(\.id)
        #expect(!blockIDs.contains("app.herdr.split-right"))
        #expect(blockIDs.count == 4)
    }

    /// Input: the copy held in Hidden under "custom-split" and the search "split", with Herdr installed. Expected: the
    /// Herdr block keeps the copy and Split Down, in that order. Why: a search finds a held copy by its preset words
    /// the way it finds an offered button, so the copy is not lost to the search.
    @Test("a search finds a copy held in Hidden by its preset words")
    func searchFindsHeldCopy() throws {
        let list = try Self.list(unused: [Self.splitRight(id: "custom-split")], query: "split")
        let herdrBlock = try #require(list.appBlocks.first)
        #expect(herdrBlock.rows.map(\.id) == ["custom-split", "app.herdr.split-down"])
    }

    /// Input: two Split Right copies in Hidden, "split-narrow" at 100 points and "split-wide" at 120 points, with Herdr
    /// installed. Expected: both copies are drawn under the Herdr heading in Split Right's place, in the order Hidden
    /// keeps them, and no fresh offer is added. Why: every Hidden copy is an item the user can show, so none is hidden
    /// from the list, and the button is never listed twice as a fresh offer.
    @Test("every Hidden copy of a button is drawn under its app heading, in the order Hidden keeps them")
    func everyHeldCopyIsDrawnUnderTheHeading() throws {
        let copies = [
            Self.splitRight(id: "split-narrow", width: .fixed(100)),
            Self.splitRight(id: "split-wide", width: .fixed(120))
        ]
        let list = try Self.list(unused: copies)
        let herdrBlock = try #require(list.appBlocks.first)
        #expect(
            herdrBlock.rows.map(\.id)
                == [
                    "app.herdr.agents", "app.herdr.tabs", "app.herdr.sidebar", "split-narrow", "split-wide",
                    "app.herdr.split-down"
                ])
    }

    /// Input: a copy in Hidden whose button no table row names, with Herdr installed. Expected: the copy stays under
    /// Custom and no block lists it. Why: only a button of the command table has an app to head its block, so any other
    /// copy keeps its place under Custom.
    @Test("a copy whose button the table does not name stays under Custom")
    func copyOutsideTheTableStaysUnderCustom() throws {
        let chromeBack = BarItem(
            id: "chrome-back", kind: .button(.appCommand(button: "app.chrome.back")), title: "Back")
        let list = try Self.list(unused: [chromeBack])
        let custom = list.sections.first { $0.section == .custom }?.rows.map(\.id) ?? []
        #expect(custom.contains("chrome-back"))
        #expect(!list.appBlocks.flatMap(\.rows).map(\.id).contains("chrome-back"))
    }

    /// Input: a copy in Hidden of a table button that has no preset, of an installed test app. Expected: the copy stays
    /// under Custom and no block is drawn for the test app. Why: without a preset there is no title or help to draw the
    /// button with, so the copy is listed as it was and no heading is drawn over nothing.
    @Test("a copy whose button has no preset stays under Custom, and its app gets no block")
    func copyWithoutPresetStaysUnderCustom() throws {
        let copy = BarItem(
            id: "test-tab", kind: .button(.appCommand(button: "app.test.tab")), title: "Test Tab")
        let testTab = AppCommandFixtures.offeredRow(buttonID: "app.test.tab", bundleID: "dev.test.app")
        let list = try Self.list(unused: [copy], installed: [Self.testApp], table: [testTab])
        let custom = list.sections.first { $0.section == .custom }?.rows.map(\.id) ?? []
        #expect(custom.contains("test-tab"))
        #expect(list.appBlocks.isEmpty)
    }

    /// Input: a plain typed button in another group under the id "app.herdr.split-right", the id of the Split Right
    /// button, with Herdr installed and its five rows offered. Expected: the Herdr block offers no Split Right row, and
    /// the typed button is listed once, under Custom. Why: another group holds that id, so the table cannot offer a new
    /// button under it, and the other group's item keeps its place.
    @Test("an id another group holds for a different item is not offered again")
    func idHeldByAnotherGroupIsNotOffered() throws {
        let typed = BarItem(id: "app.herdr.split-right", kind: .button(.typeText("Split")), title: "Typed")
        let list = try Self.list(controls: PrebuiltGroups.mediaKeys.items + [typed])
        let blockIDs = list.appBlocks.flatMap(\.rows).map(\.id)
        #expect(!blockIDs.contains("app.herdr.split-right"))
        #expect(blockIDs.count == 4)
        #expect(list.rows.filter { $0.id == "app.herdr.split-right" }.count == 1)
    }

    /// Input: a plain typed button in Hidden under the id "app.herdr.split-right", with Herdr installed and its five
    /// rows offered. Expected: the Herdr block offers no Split Right row, and the typed button is listed once, under
    /// Custom. Why: Hidden holds that id, so no row can be offered under it, since a new button under a taken id cannot
    /// be placed.
    @Test("an id Hidden holds for a different item is not offered again")
    func idHeldInHiddenForAnotherItemIsNotOffered() throws {
        let typed = BarItem(id: "app.herdr.split-right", kind: .button(.typeText("Split")), title: "Typed")
        let list = try Self.list(unused: [typed])
        let blockIDs = list.appBlocks.flatMap(\.rows).map(\.id)
        #expect(!blockIDs.contains("app.herdr.split-right"))
        #expect(blockIDs.count == 4)
        #expect(list.rows.filter { $0.id == "app.herdr.split-right" }.count == 1)
    }

    /// Input: a Split Right copy in Hidden under "custom-split", with Herdr installed and Herdr's key for Split Right
    /// no longer a command. Expected: the copy stays under the Herdr heading in Split Right's place, and no fresh Split
    /// Right row is offered. Why: the key rule decides whether a button is offered as new, while a copy the user
    /// already hid is still listed under its app.
    @Test("a Hidden copy stays under its heading when its key no longer runs a command")
    func heldCopyStaysUnderItsHeadingWhenItsKeyIsNotACommand() throws {
        let notACommand: (AppCommandRow) -> HerdrKeyAnswer = { row in
            row.buttonID == "app.herdr.split-right" ? .notACommand : .shippedDefault
        }
        let list = try Self.list(unused: [Self.splitRight(id: "custom-split")], keyAnswer: notACommand)
        let herdrBlock = try #require(list.appBlocks.first)
        #expect(
            herdrBlock.rows.map(\.id)
                == [
                    "app.herdr.agents", "app.herdr.tabs", "app.herdr.sidebar", "custom-split",
                    "app.herdr.split-down"
                ])
    }
}
