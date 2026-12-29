import Foundation
import Testing

@testable import TouchbaraCore

/// The icon fields of the Functions rows: a row carries the picture or app icon of its item, and
/// the app file its button opens, so the Settings lists draw the same icon the bar draws.
@Suite("Icon fields of the Functions rows")
struct FunctionsRowIconTests {
    /// The app file URL the builder stores for Google Chrome, and the one for Safari.
    private static let chromeURL = URL(string: "file:///Applications/Google%20Chrome.app")!
    private static let safariURL = URL(string: "file:///Applications/Safari.app")!

    /// A session of the default function-key group on a 1400 point bar, which has room for one more button.
    private func roomySession() throws -> EditSession {
        try EditFixtures.session(ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1400)
    }

    /// The row of the displayed model with `id`, which the test expects to be there.
    private func displayedRow(_ id: String, in model: FunctionsListModel) throws -> FunctionsRow {
        try #require(model.displayed.first { $0.id == id })
    }

    /// Input: a picture button placed at the start of the group. Expected: its displayed row carries the picture's file
    /// name and no app file. Why: a row draws what its item draws, so the list shows the picture the bar shows.
    @Test("a displayed row carries the picture of its item")
    func displayedRowCarriesThePicture() throws {
        var session = try roomySession()
        let picture = BarItem(
            id: "button-pic", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Pic",
            image: .picture("button-pic-1a2b3c4d.png"), width: .fixed(60))
        _ = session.insert(picture, at: 0)
        let row = try displayedRow("button-pic", in: FunctionsListModel(session: session))
        #expect(row.image == .picture("button-pic-1a2b3c4d.png"))
        #expect(row.appURL == nil)
    }

    /// Input: an Open App button with the app icon, placed at the start of the group. Expected: its row carries the app
    /// icon and the app file it opens. Why: the Settings list draws the app's own icon, from that file.
    @Test("a row of an app button carries the app icon and the app it opens")
    func appButtonRowCarriesTheAppIconAndApp() throws {
        var session = try roomySession()
        let chrome = BarItem(
            id: "button-chrome", kind: .button(.openURL(Self.chromeURL)), title: "Chrome",
            symbol: "macwindow",
            image: .appIcon, width: .fixed(60))
        _ = session.insert(chrome, at: 0)
        let row = try displayedRow("button-chrome", in: FunctionsListModel(session: session))
        #expect(row.image == .appIcon)
        #expect(row.appURL == Self.chromeURL)
        #expect(row.symbol == "macwindow")
    }

    /// Input: a built-in style Open App button with its symbol and no picture, placed at the start. Expected: no image,
    /// the symbol, and the app file it opens. Why: built-in Safari and Calc keep their symbols, so a row only
    /// draws the app icon when the item asks for it.
    @Test("an app button without an app icon keeps its symbol")
    func appButtonWithoutAnAppIconKeepsItsSymbol() throws {
        var session = try roomySession()
        let safari = BarItem(
            id: "button-safari", kind: .button(.openURL(Self.safariURL)), title: "Safari", symbol: "safari",
            width: .fixed(60))
        _ = session.insert(safari, at: 0)
        let row = try displayedRow("button-safari", in: FunctionsListModel(session: session))
        #expect(row.image == nil)
        #expect(row.symbol == "safari")
        #expect(row.appURL == Self.safariURL)
    }

    /// Input: a picture button placed on the bar and then removed, so it is kept in the inventory. Expected: its Hidden
    /// row carries the same picture. Why: the Hidden list draws the same icon as the Displayed row of the same item.
    @Test("a Hidden row carries the picture of its inventory entry")
    func hiddenRowCarriesThePicture() throws {
        var session = try roomySession()
        let picture = BarItem(
            id: "button-pic", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Pic",
            image: .picture("button-pic-1a2b3c4d.png"), width: .fixed(60))
        _ = session.insert(picture, at: 0)
        _ = session.remove("button-pic")
        let model = FunctionsListModel(session: session)
        let row = try #require(model.hidden.first { $0.id == "button-pic" })
        #expect(row.image == .picture("button-pic-1a2b3c4d.png"))
    }

    /// Input: the default function-key group with the pinned group switch row. Expected: the pinned row carries no
    /// image and no app file. Why: the switch is not an item, so it has no picture and opens no app.
    @Test("the pinned group switch row has no image and no app")
    func pinnedRowHasNoImage() throws {
        let model = FunctionsListModel(session: try roomySession())
        let pinned = try #require(model.displayed.last)
        #expect(pinned.isPinned)
        #expect(pinned.image == nil)
        #expect(pinned.appURL == nil)
    }

    /// Input: rows with a picture, with no picture, and with an app file, each given whether its image can be drawn.
    /// Expected: the picture when it can be drawn, else the symbol when the system knows it, else no icon. Why: the
    /// row uses the same rule as the button, so a missing picture falls back the same way in both lists.
    @Test("a row chooses its icon with the same rule as a button")
    func rowIconChoiceFollowsTheRule() {
        let withPicture = FunctionsRow(
            id: "a", title: "A", symbol: "star", detail: "Button", isPinned: false, isDimmed: false,
            spacerWidth: nil, image: .picture("a-1a2b3c4d.png"))
        #expect(withPicture.iconChoice(symbolKnown: true, imageDrawable: true) == .image)
        #expect(withPicture.iconChoice(symbolKnown: true, imageDrawable: false) == .symbol)
        let symbolOnly = FunctionsRow(
            id: "b", title: "B", symbol: "star", detail: "Button", isPinned: false, isDimmed: false,
            spacerWidth: nil)
        #expect(symbolOnly.iconChoice(symbolKnown: true, imageDrawable: false) == .symbol)
        let pictureOnly = FunctionsRow(
            id: "c", title: "C", symbol: nil, detail: "Button", isPinned: false, isDimmed: false,
            spacerWidth: nil, image: .picture("c-1a2b3c4d.png"))
        #expect(pictureOnly.iconChoice(symbolKnown: false, imageDrawable: false) == .noIcon)
    }
}
