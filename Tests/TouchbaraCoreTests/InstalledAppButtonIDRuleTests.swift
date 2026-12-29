import Testing

@testable import TouchbaraCore

/// An installed app's button uses the builder's id rule, so one title gives one id on both paths: the builder
/// and the Hidden list's installed apps.
@Suite("Installed app buttons use the builder's id rule")
struct InstalledAppButtonIDRuleTests {
    /// Four grid units: the width the test button is given.
    private static let width = ItemWidth.fixed(WidthUnits.width(units: 4))

    /// Input: an installed app named "1234" at "/Applications/1234.app", no id taken. Expected: id "button".
    /// Why: a name with no letter a to z leaves no word for an id, so the id falls back to the bare "button",
    /// as the builder's id and a group's id do. The id "button-1234" would be a second rule.
    @Test("a name with no letter a to z takes the bare id, as a builder button does")
    func nameWithoutLetterTakesTheBareID() {
        let app = HiddenFixtures.app("1234", at: "/Applications/1234.app", bundle: nil)
        let item = InstalledAppButton.item(for: app, takenIDs: [], width: Self.width)
        #expect(item.id == "button")
    }

    /// Input: an installed app named "1234" with the bare id "button" already taken. Expected: id "button-2".
    /// Why: the bare id is numbered like any other id, so two such buttons never share an id.
    @Test("the bare id takes the first free number when it is taken")
    func bareIDTakesTheFirstFreeNumber() {
        let app = HiddenFixtures.app("1234", at: "/Applications/1234.app", bundle: nil)
        let item = InstalledAppButton.item(for: app, takenIDs: ["button"], width: Self.width)
        #expect(item.id == "button-2")
    }
}
