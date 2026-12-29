import Foundation
import Testing

@testable import TouchbaraCore

/// The icon and the app file of a Hidden row. An installed app row draws the app's own icon and carries its
/// app file, so the view can draw the row the way the bar draws the button.
@Suite("Hidden row icons and app files")
struct HiddenRowIconTests {
    /// Input: Google Chrome found on the Mac and not on the bar. Expected: its row draws the app's icon, has
    /// no symbol and carries the app file. Why: the row shows what the bar will show once the app is added.
    @Test("an installed app row draws the app's own icon and carries its app file")
    func installedRowShowsTheAppIcon() throws {
        let chrome = HiddenFixtures.app(
            "Google Chrome", at: "/Applications/Google Chrome.app", bundle: "com.google.Chrome")
        let row = try #require(
            try HiddenFixtures.list(installed: [chrome]).rows.first { $0.id == chrome.rowID })
        #expect(row.image == .appIcon)
        #expect(row.appURL == URL(fileURLWithPath: "/Applications/Google Chrome.app"))
        #expect(row.symbol == nil)
    }

    /// Input: the built-in Calc row, an Open App button that keeps its symbol. Expected: the row carries the
    /// app file of Calculator, and no picture, since a built-in app keeps the symbol it has. Why: Safari and
    /// Calc keep their symbols, so only the app file is shared with the installed rows.
    @Test("a built-in app row carries its app file and keeps its symbol and no picture")
    func builtInAppRowKeepsItsSymbol() throws {
        let row = try #require(try HiddenFixtures.list().rows.first { $0.id == "calculator" })
        #expect(row.appURL == URL(string: "file:///System/Applications/Calculator.app"))
        #expect(row.image == nil)
        #expect(row.symbol != nil)
    }

    /// Input: the media key "previous" and the picture button "button-site", a website that carries a picture
    /// file. Expected: the media key has neither an app file nor an icon, and the website row keeps its
    /// picture name with no app file. Why: only an Open App button has an app file, and a
    /// picture is drawn as it is.
    @Test("a row that is no app has no app file, and a picture button keeps its picture")
    func picturesAndNonAppRows() throws {
        var config = ConfigDocument.defaults
        let picture = ItemImage.picture("button-site-1a2b3c4d.png")
        config.unused.append(
            BarItem(
                id: "button-site", kind: .button(.openURL(URL(string: "https://example.com")!)),
                title: "Site", image: picture, width: .fixed(100)))
        let rows = try HiddenFixtures.list(config).rows
        let previous = try #require(rows.first { $0.id == "previous" })
        #expect(previous.appURL == nil)
        #expect(previous.image == nil)
        let site = try #require(rows.first { $0.id == "button-site" })
        #expect(site.image == picture)
        #expect(site.appURL == nil)
    }
}
