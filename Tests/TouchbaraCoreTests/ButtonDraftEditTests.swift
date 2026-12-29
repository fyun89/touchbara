import Foundation
import Testing

@testable import TouchbaraCore

/// A builder draft that changes a button, or keeps several targets: each kind keeps its own entry, the title
/// and the icon follow the kind until the user sets them, and a stored button opens in the draft as it is.
@Suite("Button draft: kinds, fill-ins and editing")
struct ButtonDraftEditTests {
    private static let safari = URL(fileURLWithPath: "/Applications/Safari.app")
    private static let chrome = URL(fileURLWithPath: "/Applications/Google Chrome.app")
    private static let red = HexColor(red: 0xFF, green: 0x00, blue: 0x00)

    /// Input: Safari chosen on Open App, the kind changed to Open Website, a web address typed, the kind
    /// changed back. Expected: the app is still Safari, and the address is still there after switching to
    /// Open Website again. Why: each kind keeps its entry while the sheet lives, so switching kind
    /// never loses a target.
    @Test("switching kind keeps each kind's entry")
    func switchingKindKeepsEachEntry() {
        var draft = ButtonDraft()
        draft.chooseApp(Self.safari)
        draft.setType(.openWebsite)
        draft.setWebsite("github.com")
        draft.setType(.openApp)
        #expect(draft.appURL == Self.safari)
        draft.setType(.openWebsite)
        #expect(draft.websiteText == "github.com")
    }

    /// Input: Safari chosen, the title typed as "Browser", then Chrome chosen. Expected: the title stays
    /// "Browser", and the app icon, which the user did not pick, stays the app icon. Then a symbol
    /// picked, the kind changed to Run Script. Expected: the picked symbol stays. Why: a typed title is never
    /// filled again, and a symbol that follows the kind follows it only until the user picks one.
    @Test("a typed title stays when another app is chosen, and a picked icon stays when the kind changes")
    func typedTitleAndPickedIconStay() {
        var draft = ButtonDraft()
        draft.chooseApp(Self.safari)
        draft.setTitle("Browser")
        draft.chooseApp(Self.chrome)
        #expect(draft.title == "Browser")
        #expect(draft.icon == .appIcon)
        draft.setIcon(.symbol("star"))
        draft.setType(.runScript)
        #expect(draft.icon == .symbol("star"))
    }

    /// Input: an icon not picked, on Open App, then the kind changed to Open Website. Expected: the icon is
    /// now the globe, the kind's own icon, and the title follows the kind's target: the host of the address
    /// typed earlier. Why: until the user picks an icon or types a title, both follow the kind
    /// and its target.
    @Test("an icon and a title that were not set by the user follow the kind")
    func unsetIconAndTitleFollowTheKind() {
        var draft = ButtonDraft()
        draft.chooseApp(Self.safari)
        draft.setWebsite("example.com")
        #expect(draft.title == "Safari")
        draft.setType(.openWebsite)
        #expect(draft.icon == .symbol("globe"))
        #expect(draft.title == "example.com")
    }

    /// Input: App Icon picked on a new draft of Open App, then the kind changed to Open Website, and back to
    /// Open App. Expected: on Open Website the icon is the globe, the kind's own icon, and back on Open App
    /// the icon is the app icon again. Why: App Icon belongs to Open App only, so a picked App Icon does not
    /// carry to another kind.
    @Test("a picked App Icon follows the kind away from Open App")
    func pickedAppIconFollowsTheKind() {
        var draft = ButtonDraft()
        draft.setIcon(.appIcon)
        draft.setType(.openWebsite)
        #expect(draft.icon == .symbol("globe"))
        draft.setType(.openApp)
        #expect(draft.icon == .appIcon)
    }

    /// Input: a stored button that opens github.com with the app icon as its image, which an app button alone
    /// shows. Expected: the draft is Open Website with the globe icon, and the item it makes has the globe
    /// symbol and no app icon. Why: App Icon belongs to Open App only, so a stored App Icon on another kind
    /// opens with that kind's default icon.
    @Test("a stored App Icon on a kind other than Open App opens with that kind's icon")
    func storedAppIconOutsideOpenAppFallsBack() throws {
        let github = try #require(URL(string: "https://github.com"))
        let stored = BarItem(
            id: "button-github", kind: .button(.openURL(github)), title: "GitHub", image: .appIcon)
        let draft = try #require(ButtonDraft(editing: stored))
        #expect(draft.type == .openWebsite)
        #expect(draft.icon == .symbol("globe"))
        let item = try #require(draft.item(id: "button-github"))
        #expect(item.symbol == "globe")
        #expect(item.image == nil)
    }

    /// Input: a stored button that opens Safari with the app icon, titled "Safari", edited in the builder.
    /// Expected: the draft shows Open App, the app, the title, the app icon, and a changed app keeps the
    /// title, since the stored title is treated as set. Why: an edit starts with what the button has, and a
    /// later target change does not replace the title the user has in the button.
    @Test("editing a stored app button starts with its kind, target, title and icon")
    func editingAnAppButton() throws {
        let stored = BarItem(
            id: "button-safari", kind: .button(.openURL(Self.safari)), title: "Safari", image: .appIcon,
            width: .fixed(82))
        var draft = try #require(ButtonDraft(editing: stored))
        #expect(draft.type == .openApp)
        #expect(draft.appURL == Self.safari)
        #expect(draft.title == "Safari")
        #expect(draft.icon == .appIcon)
        draft.chooseApp(Self.chrome)
        #expect(draft.title == "Safari")
        #expect(draft.baseID == "button-safari")
    }

    /// Input: stored buttons for an https address, a shortcut and a script. Expected: each opens on its own
    /// kind with its target: the address as its full text, the key and modifiers, and the path. Why: each
    /// stored action comes back to the kind it was made with, so an edit shows what the button does.
    @Test("editing a stored web, shortcut or script button opens its own kind")
    func editingOtherKinds() throws {
        let github = try #require(URL(string: "https://github.com"))
        let web = BarItem(
            id: "button-github", kind: .button(.openURL(github)), title: "github.com", symbol: "globe")
        let keys = BarItem(
            id: "button-p", kind: .button(.keystroke(keyCode: 35, modifiers: [.shift, .command])),
            title: "⇧⌘P",
            symbol: "command")
        let script = BarItem(
            id: "button-deploy", kind: .button(.runScript(path: "/Users/me/bin/deploy.sh")), title: "deploy",
            symbol: "terminal")
        let webDraft = try #require(ButtonDraft(editing: web))
        let keysDraft = try #require(ButtonDraft(editing: keys))
        let scriptDraft = try #require(ButtonDraft(editing: script))
        #expect(webDraft.type == .openWebsite)
        #expect(webDraft.websiteText == "https://github.com")
        #expect(keysDraft.type == .sendShortcut)
        #expect(keysDraft.shortcut == ButtonShortcut(keyCode: 35, modifiers: [.shift, .command]))
        #expect(scriptDraft.type == .runScript)
        #expect(scriptDraft.scriptPath == "/Users/me/bin/deploy.sh")
    }

    /// Input: stored items the builder may not change: F1 as it ships, the media key Play, and an app preset's
    /// keystroke. Expected: no draft is made for any of them. Why: only the buttons the builder may change
    /// open in it.
    @Test("a built-in or a non-editable item does not open in the builder")
    func nonEditableItemDoesNotOpen() {
        let preset = BarItem(
            id: "app.chrome.new-tab", kind: .button(.keystroke(keyCode: 17, modifiers: [.command])),
            title: "New Tab")
        #expect(ButtonDraft(editing: PrebuiltGroups.functionKeys.items[1]) == nil)
        #expect(ButtonDraft(editing: PrebuiltGroups.mediaKeys.items[0]) == nil)
        #expect(ButtonDraft(editing: preset) == nil)
    }

    /// Input: a stored button with the symbol "star" in red, and one with the app icon and a red colour that
    /// the file would drop. Expected: the first draft shows the symbol icon with red, and the item it makes
    /// keeps red; the second draft shows the app icon and makes an item with no colour. Why: a colour belongs
    /// to a symbol, so an edit keeps it with its symbol and never writes it beside an app icon.
    @Test("a stored symbol keeps its colour, and an app icon never keeps one")
    func storedColourFollowsItsSymbol() throws {
        let starred = BarItem(
            id: "button-star", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Star",
            symbol: "star",
            symbolColor: Self.red)
        let draft = try #require(ButtonDraft(editing: starred))
        #expect(draft.icon == .symbol("star"))
        #expect(draft.symbolColor == Self.red)
        let kept = try #require(draft.item(id: "button-star"))
        #expect(kept.symbolColor == Self.red)
        var iconOnly = draft
        iconOnly.setIcon(.appIcon)
        let appItem = try #require(iconOnly.item(id: "button-star"))
        #expect(appItem.symbolColor == nil)
    }

    /// Input: the buttons of a draft with a symbol and a red colour, a picture, and an app icon, written to a
    /// config file and read back. Expected: the read items are the items the draft made. Why: every key a
    /// builder file writes is read back as it was, so a saved button keeps its colour and its icon.
    @Test("a built button is read back from the file as it was made")
    func builtButtonsRoundTripThroughTheFile() throws {
        var star = ButtonDraft(type: .sendShortcut)
        star.setShortcut(ButtonShortcut(keyCode: 35, modifiers: [.shift, .command]))
        star.setIcon(.symbol("star"))
        star.setSymbolColor(Self.red)
        var picture = ButtonDraft()
        picture.chooseApp(Self.safari)
        picture.setIcon(.picture("button-safari-1a2b3c4d.png"))
        var appIcon = ButtonDraft()
        appIcon.chooseApp(Self.chrome)
        appIcon.setSymbolColor(Self.red)
        let items = [
            try #require(star.item(id: "button-p")),
            try #require(picture.item(id: "button-safari")),
            try #require(appIcon.item(id: "button-chrome"))
        ]
        let bytes = try EditFixtures.config(functionKeys: items).encoded()
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        #expect(parsed.warnings.isEmpty)
        #expect(parsed.config.items(for: PrebuiltGroups.functionKeys.id) == items)
    }

    /// Input: a stored button with a symbol "star" and a picture, both set. The bar draws the picture.
    /// Expected: the draft shows the picture, and the item it makes keeps it. Why: the draft must draw what
    /// the bar draws, so an edit does not swap the picture for the symbol.
    @Test("a stored button with a symbol and a picture edits as the picture the bar draws")
    func storedPictureWinsOverItsSymbol() throws {
        let both = BarItem(
            id: "button-deploy", kind: .button(.runScript(path: "/Users/me/bin/deploy.sh")), title: "Deploy",
            symbol: "star", image: .picture("button-deploy-1a2b3c4d.png"))
        let draft = try #require(ButtonDraft(editing: both))
        #expect(draft.icon == .picture("button-deploy-1a2b3c4d.png"))
        let kept = try #require(draft.item(id: "button-deploy"))
        #expect(kept.image == .picture("button-deploy-1a2b3c4d.png"))
    }

    /// Input: a stored button whose title is 30 characters long, which no builder title is.
    /// Expected: the draft holds the first 24 characters, and the item it makes has a 24 character title.
    /// Why: a title takes 1 to 24 characters, so an edit cannot keep a longer title.
    @Test("a stored title longer than 24 characters is held to 24 when the button opens for editing")
    func storedTitleIsHeldToTwentyFour() throws {
        let long = BarItem(
            id: "button-long", kind: .button(.openURL(Self.safari)), title: String(repeating: "T", count: 30),
            image: .appIcon)
        let draft = try #require(ButtonDraft(editing: long))
        #expect(draft.title.count == 24)
        let item = try #require(draft.item(id: "button-long"))
        #expect(item.title.count == 24)
    }
}
