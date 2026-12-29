import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// Adding a builder button to an edit session: the button takes the Show place
/// on the shown group, or goes to Hidden when the bar has no room; its id is unique across every group and
/// Hidden; and its width is the one the builder gives it.
@Suite("Adding a builder button to the edit session")
struct EditSessionButtonsAddTests {
    private static let github = URL(string: "https://github.com")!
    private static let measure = ButtonWidth(titleWidth: { CGFloat($0.count) * 7 }, iconWidth: 18, gap: 4)

    /// A keystroke button as the builder makes it: the id and title it is given, the symbol, the image, the
    /// colour and the action. No width, so the session fits it.
    private static func made(
        _ id: String, title: String, symbol: String? = "star", image: ItemImage? = nil,
        colour: HexColor? = nil,
        action: BarAction = .keystroke(keyCode: 40, modifiers: [.option, .command])
    ) -> BarItem {
        BarItem(
            id: id, kind: .button(action), title: title, symbol: symbol, symbolColor: colour, image: image)
    }

    /// Input: a new button "New" with a star, added after "f1" on the default function-key group of a 1200
    /// point bar. Expected: the result is shown with its id, the button sits between f1 and f2, and it is 3
    /// units wide. Why: a new button lands where Show would put an item, after the selected row, and the
    /// builder gives it the width its title and icon need.
    @Test("a new button goes after the selected row and takes the width the builder gives it")
    func newButtonGoesAfterTheSelectedRow() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let outcome = session.addButton(
            Self.made("button-new", title: "New"), after: "f1", width: Self.measure)
        #expect(outcome == .shown(id: "button-new"))
        let ids = session.items.map(\.id)
        #expect(ids.firstIndex(of: "button-new") == ids.firstIndex(of: "f1").map { $0 + 1 })
        let added = try #require(session.items.first { $0.id == "button-new" })
        #expect(added.explicitWidth == .fixed(60))
    }

    /// Input: a new button added with no selected row, then with the pinned switch row selected, then with a
    /// row that is not on the group selected. Expected: each time the button is the last item, before the
    /// pinned switch row which is not an item. Why: with no usable selection a new button goes to the end of
    /// the items, as Show does.
    @Test("without a usable selection a new button goes to the end of the items")
    func withoutASelectionTheButtonGoesLast() throws {
        for selection: String? in [nil, FunctionsRow.pinnedID, "missing"] {
            var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
            _ = session.addButton(
                Self.made("button-end", title: "End"), after: selection, width: Self.measure)
            #expect(session.items.last?.id == "button-end", "selection \(selection ?? "none")")
        }
    }

    /// Input: four 100 point buttons on a 328 point bar, where only the first is drawn, and a new button
    /// added after the last one. Expected: the result is hidden under its id, the shown items are the same as
    /// before, and the button is in the unused list. Why: a full bar keeps the new button in Hidden, selected
    /// by the caller, so nothing on the bar moves.
    @Test("a full bar keeps the new button in Hidden and leaves the bar as it was")
    func fullBarKeepsTheButtonInHidden() throws {
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.fourButtonLayer()),
            layer: PrebuiltGroups.functionKeys.id, width: 328)
        let before = session.items
        let outcome = session.addButton(
            Self.made("button-new", title: "New"), after: "d", width: Self.measure)
        #expect(outcome == .hidden(id: "button-new"))
        #expect(session.items == before)
        #expect(session.resultingConfig.unused.map(\.id) == ["button-new"])
    }

    /// Input: "GitHub" added twice on the bar; then "GitHub" added on a bar where Hidden holds
    /// "button-github" and another group holds "button-github-2". Expected: "button-github-2" for the second
    /// button on the bar, and "button-github-3" for the third case. Why: an id is unique across every group
    /// and Hidden, so two buttons with one title never share an id, and the first free number is taken.
    @Test("the id of a new button is unique across every group and Hidden")
    func idIsUniqueAcrossEveryGroupAndHidden() throws {
        var twice = try EditFixtures.session(ConfigDocument.defaults, width: 1400)
        _ = twice.addButton(Self.made("button-github", title: "GitHub"), after: nil, width: Self.measure)
        let second = twice.addButton(
            Self.made("button-github", title: "GitHub"), after: nil, width: Self.measure)
        #expect(second == .shown(id: "button-github-2"))

        let held = BarItem(
            id: "button-github", kind: .button(.keystroke(keyCode: 5, modifiers: [])), title: "GitHub")
        let copy = BarItem(
            id: "button-github-2", kind: .button(.keystroke(keyCode: 5, modifiers: [])), title: "G2")
        let config = EditFixtures.config(functionKeys: [], controls: [copy], unused: [held])
        var crowded = try EditFixtures.session(config, width: 1200)
        let outcome = crowded.addButton(
            Self.made("button-github", title: "GitHub"), after: nil, width: Self.measure)
        #expect(outcome == .shown(id: "button-github-3"))
    }

    /// Input: a symbol button in red, and a picture button, each added to the bar. Expected: the placed
    /// symbol button keeps its symbol and colour, and the placed picture button keeps its picture and no
    /// symbol. Why: the copy the session places keeps every icon field the builder gave it.
    @Test("a new button keeps its symbol and colour, or its picture")
    func newButtonKeepsItsIcon() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1400)
        let red = HexColor(red: 0xFF, green: 0x00, blue: 0x00)
        let picture = ItemImage.picture("button-deploy-1a2b3c4d.png")
        let starred = Self.made("button-star", title: "Star", symbol: "star", colour: red)
        let pictured = Self.made("button-deploy", title: "Deploy", symbol: nil, image: picture)
        _ = session.addButton(starred, after: nil, width: Self.measure)
        _ = session.addButton(pictured, after: nil, width: Self.measure)
        let placedStar = try #require(session.items.first { $0.id == "button-star" })
        let placedPicture = try #require(session.items.first { $0.id == "button-deploy" })
        #expect(placedStar.symbol == "star")
        #expect(placedStar.symbolColor == red)
        #expect(placedPicture.image == picture)
        #expect(placedPicture.symbol == nil)
    }

    /// Input: an Open App button for Safari with the app icon, added to the bar. Expected: its width is 82
    /// points, 4 units, since the icon and the 6 letter title need more than 60. Why: the width of an app
    /// button is fitted to its icon and title, as every builder button is.
    @Test("an app button takes the four unit width that holds its icon and title")
    func appButtonTakesFourUnits() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let safari = Self.made(
            "button-safari", title: "Safari", symbol: nil, image: .appIcon,
            action: .openURL(URL(fileURLWithPath: "/Applications/Safari.app")))
        _ = session.addButton(safari, after: nil, width: Self.measure)
        let placed = try #require(session.items.last)
        #expect(placed.explicitWidth == .fixed(82))
    }

    /// Input: a new group added, a button added to it, and then the group removed. Expected: the group leaves
    /// the list, and the button is in Hidden with its picture and colour, so it comes back on any group. Why:
    /// a button on a user-made group works like any button, and when the group goes its custom button
    /// is kept.
    @Test("a button on a user-made group comes back to Hidden with its icon when the group is removed")
    func userGroupButtonComesBackToHidden() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        guard case .added(let group) = session.addGroup() else {
            Issue.record("the group was not added")
            return
        }
        let red = HexColor(red: 0xFF, green: 0x00, blue: 0x00)
        let picture = ItemImage.picture("button-deploy-1a2b3c4d.png")
        let item = Self.made("button-deploy", title: "Deploy", symbol: "star", image: picture, colour: red)
        let outcome = session.addButton(item, after: nil, width: Self.measure)
        #expect(outcome == .shown(id: "button-deploy"))
        let removed = session.removeGroup(group)
        #expect(removed == .applied)
        let kept = try #require(session.resultingConfig.unused.first { $0.id == "button-deploy" })
        #expect(kept.image == picture)
        #expect(kept.symbolColor == red)
    }

    /// Input: a spacer and a media key offered as buttons to the session. Expected: each is refused as not
    /// editable, and the session is as it was. Why: the builder adds only the buttons it may change,
    /// so a hand-made item is never added through it.
    @Test("only an editable button is added")
    func onlyAnEditableButtonIsAdded() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let before = session
        let spacer = BarItem(id: "button-gap", kind: .spacer)
        let media = BarItem(id: "button-play", kind: .button(.mediaKey(.playPause)), title: "Play")
        let spacerOutcome = session.addButton(spacer, after: nil, width: Self.measure)
        let mediaOutcome = session.addButton(media, after: nil, width: Self.measure)
        #expect(spacerOutcome == .notEditable)
        #expect(mediaOutcome == .notEditable)
        #expect(session == before)
    }
}
