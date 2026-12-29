import Testing

@testable import TouchbaraCore

/// A builder draft never yields an App Icon on a kind other than Open App, however the icon was set.
@Suite("Button draft: App Icon belongs to Open App only")
struct ButtonDraftAppIconRuleTests {
    /// Input: a new Open Website draft for github.com, with App Icon given to it as the icon. Expected: the draft
    /// does not show App Icon, and the item it makes has no app icon image and the kind's own globe symbol. Why:
    /// App Icon is the icon of Open App alone, so a pick on another kind must never reach the bar as an app icon.
    @Test("an App Icon given to an Open Website draft makes no App Icon item")
    func websiteDraftNeverMakesAnAppIcon() throws {
        var draft = ButtonDraft(type: .openWebsite)
        draft.setWebsite("https://github.com")
        draft.setIcon(.appIcon)
        #expect(draft.icon != .appIcon)
        let item = try #require(draft.item(id: "button-github"))
        #expect(item.image == nil)
        #expect(item.symbol == "globe")
    }

    /// Input: a Send Shortcut draft with Command-K recorded, and App Icon given to it as the icon. Expected: the
    /// item it makes has no app icon image, and the kind's own command symbol. Why: the same rule for a keyboard
    /// shortcut, which opens no app, so an app icon on it would be a wrong picture.
    @Test("an App Icon given to a Send Shortcut draft makes no App Icon item")
    func shortcutDraftNeverMakesAnAppIcon() throws {
        var draft = ButtonDraft(type: .sendShortcut)
        draft.setShortcut(ButtonShortcut(keyCode: 40, modifiers: [.command]))
        draft.setIcon(.appIcon)
        #expect(draft.icon != .appIcon)
        let item = try #require(draft.item(id: "button-k"))
        #expect(item.image == nil)
        #expect(item.symbol == "command")
    }

    /// Input: a Run Script draft for /Users/me/bin/deploy.sh, with App Icon given to it as the icon. Expected: the
    /// item it makes has no app icon image, and the kind's own terminal symbol. Why: a script is not an app, so it
    /// never shows an app's icon, whichever way the icon was set.
    @Test("an App Icon given to a Run Script draft makes no App Icon item")
    func scriptDraftNeverMakesAnAppIcon() throws {
        var draft = ButtonDraft(type: .runScript)
        draft.setScriptPath("/Users/me/bin/deploy.sh")
        draft.setIcon(.appIcon)
        #expect(draft.icon != .appIcon)
        let item = try #require(draft.item(id: "button-deploy"))
        #expect(item.image == nil)
        #expect(item.symbol == "terminal")
    }
}
