import Testing

@testable import TouchbaraCore

/// The Edit Bar tiles of the app in front: the offered buttons of that app that the shown group does not hold. A tile
/// is left out when its key is not a command, and one id never appears twice on the popup.
@Suite("Edit Bar app command offers")
struct AppCommandOffersTests {
    /// Every key answer is Herdr's shipped default, which keeps every button offered.
    private static func shipped(_: AppCommandRow) -> HerdrKeyAnswer {
        .shippedDefault
    }

    /// The tiles for `front` with the offered Herdr rows, nothing placed and every key shipped.
    private static func herdrTiles(front: String? = "dev.herdr.app", placed: Set<String> = []) -> [BarItem] {
        AppCommandOffers.offers(
            frontBundleID: front, placedIDs: placed, table: AppCommandFixtures.offeredHerdrRows,
            keyAnswer: shipped)
    }

    /// Input: Herdr in front, the five offered Herdr rows, and nothing on the shown group. Expected: five tiles, one
    /// per row, in bar order, each an app command button with the preset's title, symbol and width. Why: the popup
    /// offers the app's own buttons, drawn as the preset draws them.
    @Test("Herdr in front offers its unplaced rows as tiles, in bar order")
    func herdrInFrontOffersItsRows() throws {
        let tiles = Self.herdrTiles()
        #expect(tiles.map(\.id) == AppCommandFixtures.herdrButtonIDs)
        #expect(
            tiles.map(\.kind)
                == AppCommandFixtures.herdrButtonIDs.map { ItemKind.button(.appCommand(button: $0)) })
        let agents = try #require(tiles.first)
        #expect(agents.title == "Agents")
        #expect(agents.symbol == "sparkles")
        #expect(agents.width == AppPresets.button(id: "app.herdr.agents")?.item.width)
    }

    /// Input: Google Chrome, Touchbara itself, another app with no command row, or no app in front, with the same
    /// offered Herdr rows. Expected: no tile in any of the four cases. Why: only the app in front's own rows are
    /// offered, so the popup adds nothing for an app that has no command buttons.
    @Test("another app, Touchbara itself, or no app in front, offers no tile")
    func otherAppsOfferNoTile() {
        for front in ["com.google.Chrome", "dev.touchbara.app", "com.example.other", nil] as [String?] {
            #expect(Self.herdrTiles(front: front).isEmpty)
        }
    }

    /// Input: Herdr in front, with Split Right already on the shown group. Expected: four tiles, without Split Right.
    /// Why: a button the shown group holds is not offered again.
    @Test("a row the shown group already holds is not offered")
    func placedRowIsNotOffered() {
        let tiles = Self.herdrTiles(placed: ["app.herdr.split-right"])
        #expect(tiles.map(\.id) == AppCommandFixtures.herdrButtonIDs.filter { $0 != "app.herdr.split-right" })
    }

    /// Input: Herdr in front, with Split Down's key mapped to `.outsideSet("pane.split:left")`. Expected: that tile is
    /// missing and the other four stay. Why: a button whose key is not a command is not offered.
    @Test("a key that is not a command leaves its tile out")
    func keyNotACommandLeavesTheTileOut() {
        let answers: [String: HerdrKeyAnswer] = ["app.herdr.split-down": .outsideSet("pane.split:left")]
        let tiles = AppCommandOffers.offers(
            frontBundleID: "dev.herdr.app", placedIDs: [], table: AppCommandFixtures.offeredHerdrRows,
            keyAnswer: { answers[$0.buttonID] ?? .shippedDefault })
        #expect(tiles.map(\.id) == AppCommandFixtures.herdrButtonIDs.filter { $0 != "app.herdr.split-down" })
    }

    /// Input: an edit session on the function-keys group, started with Herdr's five tiles as the front app's offers.
    /// Expected: the session's inventory ends with the five tiles, after the group's own tiles. Why: the Edit Bar popup
    /// draws the inventory, so the app's tiles appear after the existing ones.
    @Test("the session's inventory ends with the front app's offers")
    func sessionInventoryEndsWithTheOffers() throws {
        let tiles = Self.herdrTiles()
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items)
        let session = try #require(
            EditSession(
                config: config, layer: PrebuiltGroups.functionKeys.id, barWidth: 1200, appCommandOffers: tiles
            ))
        #expect(session.appCommandOffers == tiles)
        #expect(session.inventory.suffix(tiles.count).map(\.id) == tiles.map(\.id))
    }

    /// Input: a Herdr Split Right item placed on the media-keys group, another group, and the same button offered as a
    /// tile for the front app. Expected: the popup holds that id once. Why: two tiles with one id would make the
    /// popup's selection and its drop ambiguous.
    @Test("an offer whose id the popup already shows is not offered twice")
    func offerAlreadyInThePopupIsNotOfferedTwice() {
        let placedElsewhere = BarItem(
            id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")),
            title: "Split Right", symbol: "rectangle.split.2x1")
        let controls = PrebuiltGroups.mediaKeys.items + [placedElsewhere]
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items, controls: controls)
        let inventory = EditInventory.offers(
            in: config, on: PrebuiltGroups.functionKeys.id, appCommands: Self.herdrTiles())
        #expect(inventory.filter { $0.id == "app.herdr.split-right" }.count == 1)
    }

    /// Input: an offered row and a row the table does not offer, each with the key answers
    /// `.command("pane.split:down")`, `.shippedDefault`, `.outsideSet("pane.split:left")` and `.notACommand`.
    /// Expected: the offered row is offered for the first two answers only, and the withheld row for neither.
    /// Why: the Edit Bar tile and the Hidden block read one rule for "offered", so one surface never offers a button
    /// the other refuses.
    @Test("a row is offered only when the table offers it and its key answer offers the button")
    func rowIsOfferedOnlyWhenTableAndKeyAgree() {
        let offered = AppCommandFixtures.offeredHerdrRows[0]
        let withheld = AppCommandFixtures.row(offered, offered: false)
        #expect(offered.isOffered(by: .command("pane.split:down")))
        #expect(offered.isOffered(by: .shippedDefault))
        #expect(!offered.isOffered(by: .outsideSet("pane.split:left")))
        #expect(!offered.isOffered(by: .notACommand))
        #expect(!withheld.isOffered(by: .command("pane.split:down")))
        #expect(!withheld.isOffered(by: .shippedDefault))
    }

    /// Input: the five Herdr rows with their offer withdrawn, and a key answer that records each row it is asked.
    /// Expected: no row is asked about. Why: a withheld row needs no key, so the keys file is read only for the rows
    /// the table offers.
    @Test("the key of a row the table withholds is never read")
    func withheldRowsNeverReadTheirKey() {
        var asked: [String] = []
        let withheld = AppCommandFixtures.offeredHerdrRows.map { AppCommandFixtures.row($0, offered: false) }
        _ = AppCommandOffers.offers(
            frontBundleID: "dev.herdr.app", placedIDs: [], table: withheld,
            keyAnswer: { row in
                asked.append(row.buttonID)
                return .shippedDefault
            })
        #expect(asked.isEmpty)
    }

    /// Input: the five offered Herdr rows, with Google Chrome in front, and a key answer that records each row it is
    /// asked. Expected: no row is asked about. Why: a row of another app is not offered to the app in front, so its key
    /// is not read.
    @Test("the key of a row of another app is never read")
    func otherAppsRowsNeverReadTheirKey() {
        var asked: [String] = []
        _ = AppCommandOffers.offers(
            frontBundleID: "com.google.Chrome", placedIDs: [], table: AppCommandFixtures.offeredHerdrRows,
            keyAnswer: { row in
                asked.append(row.buttonID)
                return .shippedDefault
            })
        #expect(asked.isEmpty)
    }
}
