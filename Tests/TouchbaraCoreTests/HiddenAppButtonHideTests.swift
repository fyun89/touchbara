import Foundation
import Testing

@testable import TouchbaraCore

/// A button hidden again from the bar: the Hidden list draws it under its app's heading, not under Custom. A copy that
/// another group holds keeps its place under Custom, and so does a copy whose app is not on this Mac.
@Suite("Hidden app buttons under their app heading")
struct HiddenAppButtonHideTests {
    private static let herdr = InstalledAppEntry(
        name: "Herdr", path: "/Applications/Herdr.app", bundleID: "dev.herdr.app")

    /// Every key answer is Herdr's shipped default, which keeps every button offered.
    private static func shipped(_: AppCommandRow) -> HerdrKeyAnswer {
        .shippedDefault
    }

    /// The Hidden list of the function-keys group after its Split Right button is removed from the bar, with the Herdr
    /// rows of `table` and `installed` on this Mac. Also returns the inventory index of the removed button.
    private static func listAfterHide(
        installed: [InstalledAppEntry] = [herdr], table: [AppCommandRow] = AppCommandFixtures.offeredHerdrRows
    ) throws -> (list: HiddenList, index: Int) {
        let splitRight = BarItem(
            id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")),
            title: "Split Right", symbol: "rectangle.split.2x1")
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items + [splitRight])
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.remove("app.herdr.split-right") == .applied)
        let index = try #require(session.inventory.firstIndex { $0.id == "app.herdr.split-right" })
        let list = HiddenList(
            session: session, installed: installed, ownBundleID: nil, missingPaths: [],
            bundleIDOfApp: { _ in nil },
            appCommandTable: table, appCommandKeyAnswer: shipped, query: "")
        return (list, index)
    }

    /// Input: Split Right placed on the function-keys group, then hidden again, with Herdr installed and its five rows
    /// offered. Expected: the Herdr block lists all five buttons in bar order, Split Right among them, and Custom does
    /// not list it. Why: a hidden app button returns under its app's heading, so it is not drawn under Custom.
    @Test("a hidden app button is listed under its app heading, in bar order, and not under Custom")
    func hiddenButtonIsListedUnderItsHeading() throws {
        let (list, _) = try Self.listAfterHide()
        let herdrBlock = try #require(list.appBlocks.first)
        #expect(herdrBlock.rows.map(\.id) == AppCommandFixtures.herdrButtonIDs)
        let custom = list.sections.first { $0.section == .custom }?.rows.map(\.id) ?? []
        #expect(!custom.contains("app.herdr.split-right"))
    }

    /// Input: the same list. Expected: Split Right is drawn once in the whole list. Why: a hidden button is listed
    /// under its heading only, so the list keys each row by one id.
    @Test("a hidden app button is drawn once in the whole list")
    func hiddenButtonIsDrawnOnce() throws {
        let (list, _) = try Self.listAfterHide()
        #expect(list.rows.filter { $0.id == "app.herdr.split-right" }.count == 1)
    }

    /// Input: the same list. Expected: the row is Split Right's own held copy, with its inventory source, so Show and a
    /// drag act on the item that was hidden, and with the title, help in Herdr and symbol of its preset. Why: the row
    /// reads as the preset draws every other Herdr button, and Show places the very item that was hidden.
    @Test("the row of a hidden app button reads its preset, and its source is the hidden item")
    func hiddenButtonRowReadsThePresetAndKeepsItsSource() throws {
        let (list, index) = try Self.listAfterHide()
        let row = try #require(list.appBlocks.first?.rows.first { $0.id == "app.herdr.split-right" })
        #expect(row.title == "Split Right")
        #expect(row.detail == "Split side by side in Herdr")
        #expect(row.symbol == "rectangle.split.2x1")
        #expect(row.source == .inventory(index: index))
        #expect(row.section == .custom)
    }

    /// Input: Split Right hidden again while the table withholds every Herdr row, as the app ships today, with Herdr
    /// installed. Expected: the Herdr block holds the hidden button alone, and Custom does not list it. Why: a hidden
    /// button returns under its app's heading whether or not the table offers new buttons of that app.
    @Test("a hidden app button stays under its heading while the table withholds new buttons")
    func hiddenButtonStaysUnderItsHeadingWhenRowsAreWithheld() throws {
        let withheld = AppCommandFixtures.offeredHerdrRows.map { AppCommandFixtures.row($0, offered: false) }
        let (list, _) = try Self.listAfterHide(table: withheld)
        let herdrBlock = try #require(list.appBlocks.first)
        #expect(herdrBlock.rows.map(\.id) == ["app.herdr.split-right"])
        let custom = list.sections.first { $0.section == .custom }?.rows.map(\.id) ?? []
        #expect(!custom.contains("app.herdr.split-right"))
    }

    /// Input: the same button hidden again, with Herdr not on this Mac. Expected: no Herdr block, and the button
    /// is still listed under Custom. Why: with no app there is no heading to draw it under, so the button stays
    /// visible in its old place and does not disappear from the list.
    @Test("a hidden app button whose app is not on this Mac stays under Custom")
    func hiddenButtonWithoutItsAppStaysUnderCustom() throws {
        let (list, _) = try Self.listAfterHide(installed: [])
        #expect(list.appBlocks.isEmpty)
        let custom = list.sections.first { $0.section == .custom }?.rows.map(\.id) ?? []
        #expect(custom.contains("app.herdr.split-right"))
    }

    /// Input: Split Right on the media-keys group, and a second copy of it hidden on the function-keys group under its
    /// own width, with Herdr installed. Expected: both copies are listed under Custom, and the Herdr block lists the
    /// other four buttons only. Why: a button another group holds is listed where it was before, and its id is taken,
    /// so no block lists it a second time.
    @Test("a hidden copy of a button another group holds stays under Custom, and no block lists that button")
    func hiddenCopyWithAnotherGroupStaysUnderCustom() throws {
        let splitRight = BarItem(
            id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")),
            title: "Split Right")
        let hiddenCopy = BarItem(
            id: "custom-split", kind: .button(.appCommand(button: "app.herdr.split-right")),
            title: "My Split",
            width: .fixed(120))
        let config = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items,
            controls: PrebuiltGroups.mediaKeys.items + [splitRight],
            unused: [hiddenCopy])
        let session = try EditFixtures.session(config, width: 1200)
        let list = HiddenList(
            session: session, installed: [Self.herdr], ownBundleID: nil, missingPaths: [],
            bundleIDOfApp: { _ in nil },
            appCommandTable: AppCommandFixtures.offeredHerdrRows, appCommandKeyAnswer: Self.shipped, query: ""
        )
        let custom = list.sections.first { $0.section == .custom }?.rows.map(\.id) ?? []
        #expect(custom.contains("app.herdr.split-right"))
        #expect(custom.contains("custom-split"))
        let blockIDs = list.appBlocks.flatMap(\.rows).map(\.id)
        #expect(!blockIDs.contains("app.herdr.split-right"))
        #expect(blockIDs.count == 4)
    }

    /// Input: Split Right placed on the function-keys group, the shown group, and a second copy of that button hidden
    /// in the unused items at 120 points, with Herdr installed and its five rows offered. Expected: the copy is
    /// under no heading, Custom included, and the Herdr block lists the other four buttons in bar order. Why: the
    /// shown group already holds the button, so the popup leaves the copy out of its inventory (an already
    /// shown button is not listed), and the list draws nothing for it.
    @Test("a hidden copy of a button the shown group holds is listed under no heading, Custom included")
    func hiddenCopyOfAButtonTheShownGroupHoldsIsListedNowhere() throws {
        let splitRight = BarItem(
            id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")),
            title: "Split Right")
        let hiddenCopy = BarItem(
            id: "custom-split", kind: .button(.appCommand(button: "app.herdr.split-right")),
            title: "My Split",
            width: .fixed(120))
        let config = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items + [splitRight], unused: [hiddenCopy])
        let session = try EditFixtures.session(config, width: 1200)
        let list = HiddenList(
            session: session, installed: [Self.herdr], ownBundleID: nil, missingPaths: [],
            bundleIDOfApp: { _ in nil },
            appCommandTable: AppCommandFixtures.offeredHerdrRows, appCommandKeyAnswer: Self.shipped, query: ""
        )
        let herdrBlock = try #require(list.appBlocks.first)
        let otherButtons = AppCommandFixtures.herdrButtonIDs.filter { $0 != "app.herdr.split-right" }
        #expect(herdrBlock.rows.map(\.id) == otherButtons)
        #expect(
            !list.rows.contains { $0.id == "custom-split" }, "the copy is under no heading, Custom included")
    }
}
