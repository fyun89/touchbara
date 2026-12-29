import Testing

@testable import TouchbaraCore

/// A compact row shows an item that has an icon as its icon alone. An app icon or a picture counts as an icon, as a
/// symbol does (AppViewFit "has an icon"). The numbers are the app's own: a row needs its item widths, one 6
/// point gap per item, the right-end block of 192 points and two edge insets of 14, 220 points in all with no items.
@Suite("Icons in a compact row")
struct AppViewFitIconTests {
    private static let red = HexColor(red: 0xFF, green: 0x00, blue: 0x00)

    /// Input: one button of 200 points with no symbol, titled "Chrome", with the app icon, in a bar 300 points wide.
    /// The row needs 200 + 6 + 192 + 28 = 426 points whole, so it is not full. Expected: the row is compact on one
    /// page, and the button is shown as its icon alone, with no title and the compact width of 2 units (38 points),
    /// keeping its id and its app icon. Why: a compact row shortens an item that has an icon, so an app icon button
    /// does not keep a title that the bar has no room for.
    @Test("an app icon button shortens to its icon in a compact row, as a symbol button does")
    func appIconButtonShortens() throws {
        let chrome = BarItem(
            id: "chrome", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Chrome",
            image: .appIcon,
            width: .fixed(200))
        let fit = AppViewFit.fit([chrome], keptTitles: [], width: 300, page: 0)
        #expect(fit.isCompact)
        #expect(fit.pageCount == 1)
        let shown = try #require(fit.items.first)
        #expect(shown.id == "chrome")
        #expect(shown.title == "")
        #expect(shown.width == .fixed(WidthUnits.width(units: 2)))
        #expect(shown.image == .appIcon)
    }

    /// Input: one button of 200 points with the red symbol "star" and the title "Deploy", in a bar 300 points wide.
    /// Expected: the row is compact on one page, and the symbol button keeps its symbol and its red colour. Why: the
    /// compact copy is a rebuild of the item, so it keeps the colour as well as the symbol.
    @Test("a compact row keeps the colour of a symbol button")
    func compactRowKeepsColour() throws {
        let deploy = BarItem(
            id: "deploy", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Deploy",
            symbol: "star",
            symbolColor: Self.red, width: .fixed(200))
        let fit = AppViewFit.fit([deploy], keptTitles: [], width: 300, page: 0)
        #expect(fit.isCompact)
        let shown = try #require(fit.items.first)
        #expect(shown.symbol == "star")
        #expect(shown.symbolColor == Self.red)
    }
}
