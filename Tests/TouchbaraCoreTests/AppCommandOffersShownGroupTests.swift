import Testing

@testable import TouchbaraCore

/// The Edit Bar tiles of the app in front, read from the items the shown group holds. A group keeps one copy of each
/// app command button, so a button the group holds is left out whatever id its item carries.
@Suite("Edit Bar app command offers read from the shown items")
struct AppCommandOffersShownGroupTests {
    /// Every key answer is Herdr's shipped default, which keeps every button offered.
    private static func shipped(_: AppCommandRow) -> HerdrKeyAnswer {
        .shippedDefault
    }

    /// An app command item for the button `button`, under the id `id`, as the group holds a copy of it.
    private static func appCommand(button: String, id: String) -> BarItem {
        BarItem(id: id, kind: .button(.appCommand(button: button)), title: "Copy", symbol: "star")
    }

    /// The tiles for Herdr in front, with the five offered Herdr rows and the shipped keys, over `shown`.
    private static func herdrTiles(shown: [BarItem]) -> [BarItem] {
        AppCommandOffers.offers(
            frontBundleID: "dev.herdr.app", shown: shown, table: AppCommandFixtures.offeredHerdrRows,
            keyAnswer: shipped)
    }

    /// Input: Herdr in front, and a shown group that holds Split Right under the id "app.herdr.split-right-2", a copy
    /// of the button under another id. Expected: four tiles, without Split Right. Why: the group holds that button,
    /// whatever its id, so the popup does not offer a second copy of it.
    @Test("a copy of a button under another id leaves its tile out")
    func copyUnderAnotherIDLeavesTileOut() {
        let shown = [Self.appCommand(button: "app.herdr.split-right", id: "app.herdr.split-right-2")]
        #expect(
            Self.herdrTiles(shown: shown).map(\.id)
                == AppCommandFixtures.herdrButtonIDs.filter { $0 != "app.herdr.split-right" })
    }

    /// Input: Herdr in front, and a shown group that holds Next agent and Split Right. Expected: three tiles, Next tab,
    /// the sidebar and Split Down, in bar order. Why: every button the group holds is left out, and the rest keep their
    /// order.
    @Test("every button the shown group holds is left out, and the rest keep their order")
    func everyHeldButtonIsLeftOut() {
        let shown = [
            Self.appCommand(button: "app.herdr.agents", id: "app.herdr.agents"),
            Self.appCommand(button: "app.herdr.split-right", id: "app.herdr.split-right")
        ]
        #expect(
            Self.herdrTiles(shown: shown).map(\.id)
                == ["app.herdr.tabs", "app.herdr.sidebar", "app.herdr.split-down"])
    }

    /// Input: Herdr in front, and a shown group that holds a plain button that types text, and a spacer. Expected: all
    /// five Herdr tiles. Why: only an app command button holds a row, so the other items leave every row on offer.
    @Test("items that are not app command buttons hold no row")
    func otherItemsHoldNoRow() {
        let shown = [
            BarItem(id: "typed", kind: .button(.typeText("hello")), title: "Hello", symbol: "text.cursor"),
            BarItem(id: "spacer-1", kind: .spacer)
        ]
        #expect(Self.herdrTiles(shown: shown).map(\.id) == AppCommandFixtures.herdrButtonIDs)
    }

    /// Input: Herdr in front, with nothing on the shown group, asked once by the shown-items rule and once by the
    /// placed-id rule with an empty set. Expected: the two answers are equal, and both are the five Herdr buttons. Why:
    /// the shown-items rule reads the placed-id rule, so the two must not drift apart.
    @Test("an empty shown group offers the same tiles as the placed-id rule with nothing placed")
    func emptyShownGroupMatchesPlacedIDRule() {
        let byItems = Self.herdrTiles(shown: [])
        let byIDs = AppCommandOffers.offers(
            frontBundleID: "dev.herdr.app", placedIDs: [], table: AppCommandFixtures.offeredHerdrRows,
            keyAnswer: Self.shipped)
        #expect(byItems == byIDs)
        #expect(byItems.map(\.id) == AppCommandFixtures.herdrButtonIDs)
    }

    /// Input: Google Chrome in front, and a shown group that holds Split Right. Expected: no tile. Why: a shown group
    /// does not add tiles for an app that has no command buttons, so the front app alone decides what is offered.
    @Test("another app in front offers no tile, whatever the shown group holds")
    func otherAppInFrontOffersNothing() {
        let shown = [Self.appCommand(button: "app.herdr.split-right", id: "app.herdr.split-right")]
        let tiles = AppCommandOffers.offers(
            frontBundleID: "com.google.Chrome", shown: shown, table: AppCommandFixtures.offeredHerdrRows,
            keyAnswer: Self.shipped)
        #expect(tiles.isEmpty)
    }
}
