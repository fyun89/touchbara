import Foundation
import Testing

@testable import TouchbaraCore

/// The icon fields through the edit session: a resize, an insert that takes a new id, and a built-in that has been
/// recoloured. Every rebuilt item keeps its colour and its image, and a built-in with a changed colour or picture is a
/// custom item.
@Suite("Icon fields through the edit session")
struct EditSessionIconFieldsTests {
    private static let red = HexColor(red: 0xFF, green: 0x00, blue: 0x00)
    private static let picture = ItemImage.picture("button-deploy-1a2b3c4d.png")

    /// A custom keystroke button of 100 points, titled "Deploy", with the red symbol "star".
    private static func colouredButton() -> BarItem {
        BarItem(
            id: "deploy", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Deploy",
            symbol: "star",
            symbolColor: Self.red, width: .fixed(100))
    }

    /// A copy of `item` with the colour red, with the same id, kind, title, symbol and width.
    private static func recoloured(_ item: BarItem) -> BarItem {
        BarItem(
            id: item.id, kind: item.kind, title: item.title, symbol: item.symbol, symbolColor: Self.red,
            width: item.explicitWidth)
    }

    /// A copy of `item` with the picture `Self.picture`, with the same id, kind, title, symbol, colour and width.
    private static func pictured(_ item: BarItem) -> BarItem {
        BarItem(
            id: item.id, kind: item.kind, title: item.title, symbol: item.symbol,
            symbolColor: item.symbolColor, image: Self.picture, width: item.explicitWidth)
    }

    /// Input: the red symbol button on the function-key group of a 1000 point bar, resized to 5 units and then to
    /// Auto. Expected: both resizes apply, and the item keeps its red colour after each. Why: a resize rebuilds the
    /// item, so the copy must keep the colour, whether it has a width or is Auto.
    @Test("a resize keeps the colour of a symbol button, at a width and at Auto")
    func resizeKeepsColour() throws {
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [Self.colouredButton()]), width: 1000)
        #expect(session.resize("deploy", units: 5) == .applied)
        #expect(session.items.first?.symbolColor == Self.red)
        #expect(session.resize("deploy", units: nil) == .applied)
        #expect(session.items.first?.symbolColor == Self.red)
    }

    /// Input: two buttons, one with the app icon and one with a picture, each resized to 5 units on a 1000 point bar.
    /// Expected: both resizes apply, and each item keeps its own image. Why: the copy of a resize keeps the picture
    /// and the app icon as well as the colour.
    @Test("a resize keeps the app icon and the picture of a button")
    func resizeKeepsImages() throws {
        let chrome = BarItem(
            id: "chrome", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Chrome",
            image: .appIcon,
            width: .fixed(100))
        let deploy = BarItem(
            id: "deploy", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Deploy",
            image: Self.picture,
            width: .fixed(100))
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [chrome, deploy]), width: 1000)
        #expect(session.resize("chrome", units: 5) == .applied)
        #expect(session.resize("deploy", units: 5) == .applied)
        #expect(session.items[0].image == .appIcon)
        #expect(session.items[1].image == Self.picture)
    }

    /// Input: the red symbol button with a picture, inserted at the front of its own group, so its id is already taken
    /// and the copy becomes "deploy-2". Expected: the inserted copy has the id "deploy-2", and keeps the red colour and
    /// the picture. Why: the copy made for a taken id is a rebuild like a resize, so it keeps every field.
    @Test("an insert that takes a new id keeps the colour and the picture of the copy")
    func insertCopyKeepsFields() throws {
        let deploy = BarItem(
            id: "deploy", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Deploy",
            symbol: "star",
            symbolColor: Self.red, image: Self.picture, width: .fixed(100))
        var session = try EditFixtures.session(EditFixtures.config(functionKeys: [deploy]), width: 1000)
        #expect(session.insert(deploy, at: 0) == .applied)
        let copy = try #require(session.items.first)
        #expect(copy.id == "deploy-2")
        #expect(copy.symbolColor == Self.red)
        #expect(copy.image == Self.picture)
    }

    /// Input: the prebuilt Play button of Media Keys, recoloured red, beside the untouched prebuilt Play button.
    /// Expected: the untouched one is still a built-in, and the recoloured one is not a built-in and is not the same
    /// item as the prebuilt one. Why: a built-in with a changed colour is a custom item, which is how the rule keeps
    /// it when it is removed.
    @Test("a built-in with a changed colour is custom, not the same item as the prebuilt one")
    func recolouredBuiltInIsCustom() throws {
        let play = try #require(PrebuiltGroups.mediaKeys.items.first { $0.id == "play" })
        let changed = Self.recoloured(play)
        #expect(EditRules.isBuiltIn(play))
        #expect(EditRules.isBuiltIn(changed) == false)
        #expect(EditRules.isSameItem(changed, play) == false)
    }

    /// Input: Media Keys with its Play button recoloured red, and the session removes that Play button. Expected: the
    /// removed item is kept in unused with its red colour. Why: a custom item is kept when it is removed, so it can
    /// come back later (EditRules.isKept), and a recoloured built-in is custom.
    @Test("removing a recoloured built-in keeps it in unused, as a custom item")
    func removingRecolouredBuiltInKeepsIt() throws {
        let controls = PrebuiltGroups.mediaKeys.items.map { $0.id == "play" ? Self.recoloured($0) : $0 }
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items, controls: controls),
            layer: PrebuiltGroups.mediaKeys.id, width: 1000)
        #expect(session.remove("play") == .applied)
        let kept = session.resultingConfig.unused.first { $0.id == "play" }
        #expect(kept?.symbolColor == Self.red)
    }

    /// Input: the prebuilt Play button of Media Keys with the picture button-deploy-1a2b3c4d.png, which a user sets by
    /// hand, and the session removes that Play button. Expected: the Play button with the picture is not a built-in,
    /// and the removed item is kept in unused with its picture. Why: the picture half of the built-in comparison, so a
    /// built-in with a changed picture is custom and is kept when it is removed.
    @Test("a built-in with a changed picture is custom, and removing it keeps it in unused with the picture")
    func pictureChangedBuiltInIsCustom() throws {
        let play = try #require(PrebuiltGroups.mediaKeys.items.first { $0.id == "play" })
        #expect(EditRules.isBuiltIn(play))
        #expect(EditRules.isBuiltIn(Self.pictured(play)) == false)
        let controls = PrebuiltGroups.mediaKeys.items.map { $0.id == "play" ? Self.pictured($0) : $0 }
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items, controls: controls),
            layer: PrebuiltGroups.mediaKeys.id, width: 1000)
        #expect(session.remove("play") == .applied)
        let kept = session.resultingConfig.unused.first { $0.id == "play" }
        #expect(kept?.image == Self.picture)
    }
}
