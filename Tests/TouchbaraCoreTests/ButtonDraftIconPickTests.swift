import Foundation
import Testing

@testable import TouchbaraCore

/// What picking an icon or a colour in the icon popover does to the button draft.
/// A symbol takes its colour, an app icon and a picture take none, and no icon takes the title alone.
/// A colour held while a picture shows is kept, and is written again with the next symbol.
@Suite("Picking an icon or a colour in the draft")
struct ButtonDraftIconPickTests {
    /// The app file the builder stores for Google Chrome.
    private static let chrome = URL(string: "file:///Applications/Google%20Chrome.app")!
    /// The app file of Safari, a second app for the change of target.
    private static let safari = URL(string: "file:///Applications/Safari.app")!
    /// A picture name in the form the builder gives it.
    private static let pictureName = "button-chrome-1a2b3c4d.png"
    /// The red of the Red swatch.
    private static let red = HexColor(red: 0xFF, green: 0x45, blue: 0x3A)

    /// A new Send Shortcut draft with Command P recorded, so the draft makes a bar item.
    private static func shortcutDraft() -> ButtonDraft {
        var draft = ButtonDraft(type: .sendShortcut)
        draft.setShortcut(ButtonShortcut(keyCode: 35, modifiers: [.command]))
        return draft
    }

    /// A new Open App draft for Chrome, which starts on the app's own icon.
    private static func appDraft() -> ButtonDraft {
        var draft = ButtonDraft()
        draft.chooseApp(chrome)
        return draft
    }

    /// Input: a red colour, then the star symbol picked on a shortcut draft. Expected: both picks apply, the
    /// draft shows the star, and the item carries the star with its red colour and no picture. Why: a symbol
    /// takes the colour the row holds.
    @Test("picking a symbol sets it, and the colour of the row is written with it")
    func symbolPickWritesTheSymbolAndItsColour() throws {
        var draft = Self.shortcutDraft()
        let coloured = draft.apply(.colour(Self.red))
        let starred = draft.apply(.icon(.symbol("star")))
        #expect(coloured)
        #expect(starred)
        #expect(draft.icon == .symbol("star"))
        let item = try #require(draft.item(id: "button-pick"))
        #expect(item.symbol == "star")
        #expect(item.symbolColor == Self.red)
        #expect(item.image == nil)
    }

    /// Input: App Icon picked on an Open App draft. Expected: the draft shows the app's icon, and the item
    /// carries the app icon with no symbol and no colour. Why: the app's own icon is the icon of an Open App
    /// button, and the colour belongs to a symbol only.
    @Test("picking App Icon on Open App writes the app's icon and no colour")
    func appIconPickWritesTheAppIcon() throws {
        var draft = Self.appDraft()
        let applied = draft.apply(.icon(.appIcon))
        #expect(applied)
        #expect(draft.icon == .appIcon)
        let item = try #require(draft.item(id: "button-pick"))
        #expect(item.image == .appIcon)
        #expect(item.symbol == nil)
        #expect(item.symbolColor == nil)
    }

    /// Input: App Icon shows on an Open App draft, then a colour is picked. Expected: the pick changes nothing,
    /// and the draft holds no colour. Why: the colour row is disabled for an app icon, so a colour pick
    /// has no place to go.
    @Test("a colour picked while an app icon shows changes nothing")
    func colourIsRefusedForAnAppIcon() {
        var draft = Self.appDraft()
        draft.apply(.icon(.appIcon))
        let refused = draft.apply(.colour(Self.red))
        #expect(!refused)
        #expect(draft.symbolColor == nil)
    }

    /// Input: a picture picked on a shortcut draft whose title is the shortcut's text. Expected: the draft
    /// shows the picture, the item carries the picture with no symbol and no colour, and the title is unchanged.
    /// Why: a picture is drawn as it is, never tinted, and a pick of the icon does not rename the button.
    @Test("picking a picture writes the picture, no colour, and keeps the title")
    func pictureWritesThePictureAndKeepsTheTitle() throws {
        var draft = Self.shortcutDraft()
        let titleBefore = draft.title
        let applied = draft.apply(.icon(.picture(Self.pictureName)))
        #expect(applied)
        #expect(draft.icon == .picture(Self.pictureName))
        let item = try #require(draft.item(id: "button-pick"))
        #expect(item.image == .picture(Self.pictureName))
        #expect(item.symbol == nil)
        #expect(item.symbolColor == nil)
        #expect(item.title == titleBefore)
    }

    /// Input: a red colour picked, then a picture picked, then the star symbol picked again. Expected: while the
    /// picture shows the item carries no colour, and the star comes back with the red the row still held.
    /// Why: the colour belongs to the symbol, so the draft keeps it while another icon shows.
    @Test("a colour held while a picture shows is written again with the next symbol")
    func heldColourComesBackWithTheNextSymbol() throws {
        var draft = Self.shortcutDraft()
        draft.apply(.colour(Self.red))
        draft.apply(.icon(.picture(Self.pictureName)))
        #expect(try #require(draft.item(id: "button-pick")).symbolColor == nil)
        draft.apply(.icon(.symbol("star")))
        #expect(try #require(draft.item(id: "button-pick")).symbolColor == Self.red)
    }

    /// Input: a picture picked on an Open App draft, then the app changed to Safari. Expected: the draft keeps
    /// the picture. Why: a picked icon is the user's own choice, so a change of target keeps it.
    @Test("a picked picture stays through a change of app")
    func pickedPictureSurvivesAnAppChange() {
        var draft = Self.appDraft()
        draft.apply(.icon(.picture(Self.pictureName)))
        draft.chooseApp(Self.safari)
        #expect(draft.icon == .picture(Self.pictureName))
    }

    /// Input: no icon picked on an Open App draft that showed the app's icon, then a colour picked. Expected:
    /// the item has no symbol and no picture, its title stays, and the colour is applied and written with the
    /// next symbol. Why: None is a pick like any other, and the colour row stays enabled for no icon.
    @Test("picking no icon leaves the title alone, and a colour can be picked then")
    func noIconPickClearsTheIconOnly() throws {
        var draft = Self.appDraft()
        let titleBefore = draft.title
        let applied = draft.apply(.icon(.noIcon))
        #expect(applied)
        let bare = try #require(draft.item(id: "button-pick"))
        #expect(bare.symbol == nil)
        #expect(bare.image == nil)
        #expect(bare.title == titleBefore)
        let coloured = draft.apply(.colour(Self.red))
        #expect(coloured)
        draft.apply(.icon(.symbol("star")))
        #expect(try #require(draft.item(id: "button-pick")).symbolColor == Self.red)
    }
}
