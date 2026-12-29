import Foundation
import Testing

@testable import TouchbaraCore

/// The app blocks of the Hidden list: the buttons of each installed app that the command table offers, under a heading
/// with the app's name. A button the list already draws, or one whose Herdr key is not a command, is left out.
@Suite("Hidden app blocks")
struct HiddenAppRowsTests {
    private static let herdr = InstalledAppEntry(
        name: "Herdr", path: "/Applications/Herdr.app", bundleID: "dev.herdr.app")
    private static let chrome = InstalledAppEntry(
        name: "Google Chrome", path: "/Applications/Google Chrome.app", bundleID: "com.google.Chrome")
    private static let finder = InstalledAppEntry(
        name: "Finder", path: "/System/Library/CoreServices/Finder.app", bundleID: "com.apple.finder")

    /// Every key answer is Herdr's shipped default, which keeps every button offered.
    private static func shipped(_: AppCommandRow) -> HerdrKeyAnswer {
        .shippedDefault
    }

    /// The Herdr block of the offered rows, for Herdr installed, nothing taken and no search, as the tests need it.
    private static func herdrBlocks(
        installed: [InstalledAppEntry] = [herdr], taken: Set<String> = [], query: String = "",
        keyAnswer: (AppCommandRow) -> HerdrKeyAnswer = shipped
    ) -> [HiddenAppBlock] {
        HiddenAppRows.blocks(
            table: AppCommandFixtures.offeredHerdrRows, installed: installed, takenIDs: taken, query: query,
            keyAnswer: keyAnswer)
    }

    /// Input: the five offered Herdr rows and no installed app. Expected: no block. Why: a block belongs to an
    /// installed app, so without Herdr on this Mac its heading is not drawn.
    @Test("no installed app gives no block")
    func noInstalledAppGivesNoBlock() {
        #expect(Self.herdrBlocks(installed: []).isEmpty)
    }

    /// Input: Herdr installed and the shipped table, whose rows are not offered yet. Expected: no block. Why: until the
    /// live checks pass the Herdr buttons stay off the Hidden list, so no heading is drawn over nothing.
    @Test("an installed app with no offered row gives no block")
    func notOfferedRowsGiveNoBlock() {
        let blocks = HiddenAppRows.blocks(
            table: AppCommandTable.rows, installed: [Self.herdr], takenIDs: [], query: "",
            keyAnswer: Self.shipped)
        #expect(blocks.isEmpty)
    }

    /// Input: Herdr installed, the five offered rows, and Split Right already drawn by the list. Expected: the block
    /// lists the other four, in bar order. Why: the list keys its rows by id, so a button the list already draws is
    /// never offered a second time.
    @Test("a row whose id the list already draws is left out")
    func takenIDsAreLeftOut() throws {
        let blocks = Self.herdrBlocks(taken: ["app.herdr.split-right"])
        let herdrBlock = try #require(blocks.first)
        #expect(
            herdrBlock.rows.map(\.id)
                == ["app.herdr.agents", "app.herdr.tabs", "app.herdr.sidebar", "app.herdr.split-down"])
    }

    /// Input: Herdr installed and the five offered rows. Expected: the block lists Next agent, Next tab, the sidebar,
    /// Split Right and Split Down, which is the bar order of the preset. Why: a block lists its buttons in the order
    /// the preset gives them.
    @Test("rows keep the preset order")
    func rowsKeepThePresetOrder() {
        #expect(Self.herdrBlocks().first?.rows.map(\.id) == AppCommandFixtures.herdrButtonIDs)
    }

    /// Input: Google Chrome and Herdr installed, each with an offered row (Chrome's back and Herdr's Next agent).
    /// Expected: the Chrome block comes first, and the headings read "Chrome Buttons" and "Herdr Buttons". Why: the
    /// blocks sit A to Z by app name, so the Hidden list reads in the same order every time.
    @Test("blocks sort A to Z by app name, with a heading for each")
    func blocksSortByAppName() {
        let table =
            AppCommandFixtures.offeredHerdrRows + [
                AppCommandFixtures.offeredRow(buttonID: "app.chrome.back", bundleID: "com.google.Chrome")
            ]
        let blocks = HiddenAppRows.blocks(
            table: table, installed: [Self.herdr, Self.chrome], takenIDs: [], query: "",
            keyAnswer: Self.shipped)
        #expect(blocks.map(\.heading) == ["Chrome Buttons", "Herdr Buttons"])
    }

    /// Input: Herdr installed and the five offered rows, the first of them being Next agent. Expected: its title is
    /// "Agents", its detail "Next agent in Herdr", its symbol the preset's sparkles, and its source the app command
    /// button. Why: the row reads as the preset draws the button, and its source is what a Show or a drop acts on.
    @Test("a row reads its title, its help in its app, and its symbol")
    func rowReadsTitleDetailAndSymbol() throws {
        let agents = try #require(Self.herdrBlocks().first?.rows.first)
        #expect(agents.title == "Agents")
        #expect(agents.detail == "Next agent in Herdr")
        #expect(agents.symbol == "sparkles")
        #expect(agents.source == .appCommand(id: "app.herdr.agents"))
        #expect(agents.section == .custom)
        #expect(agents.appPath == nil)
    }

    /// Input: Herdr installed, the five offered rows, Split Right's key answer `.notACommand`, Next tab's
    /// `.outsideSet("pane.split:left")`, and Split Down's `.command("pane.split:down")`, a command of the table.
    /// Expected: the block holds Next agent, the sidebar and Split Down, and Split Down keeps its title. Why: a key
    /// that is not a command, or runs outside the table, leaves its button out, while a remap inside the table still
    /// offers the button.
    @Test("a key that is not a command, or runs outside the table, leaves its button out")
    func keyAnswersDecideWhichRowsAreOffered() throws {
        let answers: [String: HerdrKeyAnswer] = [
            "app.herdr.split-right": .notACommand,
            "app.herdr.tabs": .outsideSet("pane.split:left"),
            "app.herdr.split-down": .command("pane.split:down")
        ]
        let blocks = Self.herdrBlocks(keyAnswer: { answers[$0.buttonID] ?? .shippedDefault })
        let rows = try #require(blocks.first).rows
        #expect(rows.map(\.id) == ["app.herdr.agents", "app.herdr.sidebar", "app.herdr.split-down"])
        #expect(rows.last?.title == "Split Down")
    }

    /// Input: Herdr installed and the five offered rows, searched for "split", then for "zzz". Expected: "split" keeps
    /// the two splits under the Herdr heading, and "zzz" leaves no block at all. Why: the search matches a row by its
    /// title and detail, and a heading with no match is not drawn.
    @Test("a search keeps the matching rows, and a block with none is dropped")
    func searchKeepsMatchingRowsAndDropsEmptyBlocks() throws {
        let split = try #require(Self.herdrBlocks(query: "split").first)
        #expect(split.rows.map(\.id) == ["app.herdr.split-right", "app.herdr.split-down"])
        #expect(Self.herdrBlocks(query: "zzz").isEmpty)
    }

    /// Input: the function-keys group with a website button in its unused entries, Herdr and Finder installed, and
    /// the five offered Herdr rows, drawn as the Hidden list draws them. Expected: Custom's heading and its entry
    /// come first, then "Herdr Buttons" with its five entries, then Apps with its entries. Why: the app blocks sit
    /// between Custom and Apps.
    @Test("app blocks sit between Custom and Apps in the drawn list")
    func appBlocksSitBetweenCustomAndApps() throws {
        let rows = try Self.drawnRows(query: "")
        let custom = try #require(rows.firstIndex(of: .heading(.custom)))
        let herdr = try #require(rows.firstIndex(of: .appHeading("Herdr Buttons")))
        let apps = try #require(rows.firstIndex(of: .heading(.apps)))
        #expect(custom < herdr)
        #expect(herdr < apps)
        #expect(rows.contains(.entry(try Self.agentsRow())))
    }

    /// Input: the same list searched for "split", which matches only the two Herdr splits and no other row. Expected:
    /// no no-match message, and both splits are drawn under the Herdr heading. Why: an app row counts as a match, so
    /// the list is not empty and no message says otherwise.
    @Test("a search that matches only an app row shows no no-match message")
    func searchMatchingOnlyAnAppRowShowsNoNoMatch() throws {
        let rows = try Self.drawnRows(query: "split")
        #expect(!rows.contains(.message(.noMatch)))
        #expect(rows.contains(.appHeading("Herdr Buttons")))
    }

    /// Input: an app heading and an app entry. Expected: the heading has no selectable id, and the entry is selected
    /// by its own id. Why: a heading is never selected, while a button selects like any other entry.
    @Test("an app heading is never selected, and an app row is selected by its id")
    func appHeadingIsNeverSelected() throws {
        #expect(HiddenDisplayRow.appHeading("Herdr Buttons").selectableID == nil)
        let agents = try Self.agentsRow()
        #expect(HiddenDisplayRow.entry(agents).selectableID == "app.herdr.agents")
    }

    /// The Hidden list of the function-keys group in `config`, with Herdr installed and its five rows offered, read
    /// with the shipped key answer and no search.
    private static func herdrList(config: ConfigDocument) throws -> HiddenList {
        let session = try EditFixtures.session(config, width: 1200)
        return HiddenList(
            session: session, installed: [herdr], ownBundleID: nil, missingPaths: [],
            bundleIDOfApp: { _ in nil }, appCommandTable: AppCommandFixtures.offeredHerdrRows,
            appCommandKeyAnswer: shipped, query: "")
    }

    /// Input: Herdr installed with its five rows offered, and Split Down placed on the function-keys group the list
    /// shows. Expected: the Herdr block lists the other four rows in bar order, and Split Down is not listed again.
    /// Why: a button the shown group holds is never drawn twice, since the list keys its rows by id.
    @Test("a button already on the shown group is left out of its app block")
    func shownGroupButtonIsLeftOut() throws {
        let splitDown = BarItem(
            id: "app.herdr.split-down", kind: .button(.appCommand(button: "app.herdr.split-down")),
            title: "Split Down", symbol: "rectangle.split.1x2")
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items + [splitDown])
        let list = try Self.herdrList(config: config)
        let block = try #require(list.appBlocks.first)
        #expect(
            block.rows.map(\.id)
                == ["app.herdr.agents", "app.herdr.tabs", "app.herdr.sidebar", "app.herdr.split-right"])
    }

    /// Input: Herdr installed with its five rows offered, and Split Right placed on the media-keys group, which is
    /// another group than the one the list shows. Expected: Split Right is listed once, under Custom from the
    /// inventory, and the Herdr block does not list it. Why: the inventory already draws the button, so its id is
    /// taken, and Show and the selection act on one row per id.
    @Test("a button placed on another group is listed once, under Custom")
    func otherGroupButtonIsListedOnce() throws {
        let splitRight = BarItem(
            id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")),
            title: "Split Right", symbol: "rectangle.split.2x1")
        let config = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items,
            controls: PrebuiltGroups.mediaKeys.items + [splitRight])
        let list = try Self.herdrList(config: config)
        let custom = list.sections.first { $0.section == .custom }?.rows.map(\.id) ?? []
        #expect(custom.contains("app.herdr.split-right"))
        #expect(!list.appBlocks.flatMap(\.rows).map(\.id).contains("app.herdr.split-right"))
        #expect(list.rows.filter { $0.id == "app.herdr.split-right" }.count == 1)
    }

    /// Input: the five Herdr rows with their offer withdrawn, Herdr installed, and a key answer that records each row
    /// it is asked. Expected: no row is asked about. Why: a withheld row needs no key, so the keys file is read only
    /// for the rows the table offers.
    @Test("the key of a row the table withholds is never read")
    func withheldRowsNeverReadTheirKey() {
        var asked: [String] = []
        let withheld = AppCommandFixtures.offeredHerdrRows.map { AppCommandFixtures.row($0, offered: false) }
        _ = HiddenAppRows.blocks(
            table: withheld, installed: [Self.herdr], takenIDs: [], query: "",
            keyAnswer: { row in
                asked.append(row.buttonID)
                return .shippedDefault
            })
        #expect(asked.isEmpty)
    }

    /// The Hidden list for the function-keys group, with a website button among its unused entries, Herdr and Finder
    /// installed, and the five offered Herdr rows, searched for `query`, drawn as the Functions tab draws it.
    private static func drawnRows(query: String) throws -> [HiddenDisplayRow] {
        let site = BarItem(
            id: "site",
            kind: .button(.openURL(URL(string: "https://example.com") ?? URL(fileURLWithPath: "/"))),
            title: "Example")
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items, unused: [site])
        let session = try EditFixtures.session(config, width: 1200)
        let list = HiddenList(
            session: session, installed: [herdr, finder], ownBundleID: nil, missingPaths: [],
            bundleIDOfApp: { _ in nil }, appCommandTable: AppCommandFixtures.offeredHerdrRows,
            appCommandKeyAnswer: shipped, query: query)
        return HiddenDisplay.rows(of: list, apps: .ready)
    }

    /// The Next agent row of the Herdr block, as the Hidden list draws it.
    private static func agentsRow() throws -> HiddenRow {
        try #require(herdrBlocks().first?.rows.first)
    }
}
