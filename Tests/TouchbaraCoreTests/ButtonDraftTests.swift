import Foundation
import Testing

@testable import TouchbaraCore

/// A new builder button before it is added: the target of each kind, the title and icon
/// it fills from the target, the one note the sheet shows, and the bar item the button becomes.
@Suite("New button draft")
struct ButtonDraftTests {
    private static let safari = URL(fileURLWithPath: "/Applications/Safari.app")
    private static let red = HexColor(red: 0xFF, green: 0x00, blue: 0x00)

    /// Input: a new draft, nothing chosen. Expected: the kind Open App, no app, an empty title, the app icon,
    /// no note, Add not allowed and no item. Why: a new button starts with nothing to add, and an empty
    /// target shows no note, since the empty field already says what is missing.
    @Test("a new draft starts on Open App with nothing to add and no note")
    func newDraftStartsEmpty() {
        let draft = ButtonDraft()
        #expect(draft.type == .openApp)
        #expect(draft.appURL == nil)
        #expect(draft.title.isEmpty)
        #expect(draft.icon == .appIcon)
        #expect(draft.note == nil)
        #expect(!draft.canAdd)
        #expect(draft.item(id: "button-x") == nil)
    }

    /// Input: Safari chosen on a new draft, then the item made under id "button-safari". Expected: the title
    /// "Safari" and the app icon fill in, Add is allowed, and the item opens the app file with the app icon
    /// and no symbol. Why: choosing an app is enough to add it, and an app shows its own icon.
    @Test("choosing an app fills the title and the app icon, and makes the button")
    func choosingAnAppMakesTheButton() throws {
        var draft = ButtonDraft()
        let chosen = draft.chooseApp(Self.safari)
        #expect(chosen)
        #expect(draft.title == "Safari")
        #expect(draft.icon == .appIcon)
        #expect(draft.canAdd)
        let item = try #require(draft.item(id: "button-safari"))
        #expect(item.id == "button-safari")
        #expect(item.kind == .button(.openURL(Self.safari)))
        #expect(item.title == "Safari")
        #expect(item.symbol == nil)
        #expect(item.image == .appIcon)
        #expect(item.explicitWidth == nil, "the width is fitted by the session, not by the draft")
    }

    /// Input: a file that is not an app, a text file, offered as the app. Expected: the choice is refused and
    /// the draft is as it was. Why: the Open App kind opens applications only, so a text file never
    /// becomes the target.
    @Test("a file that is not an app is refused and the draft stays as it was")
    func nonAppIsRefused() {
        var draft = ButtonDraft()
        let before = draft
        let accepted = draft.chooseApp(URL(fileURLWithPath: "/Users/me/notes.txt"))
        #expect(!accepted)
        #expect(draft == before)
    }

    /// Input: a draft on Open Website, then an app dragged from Finder onto it, with a title the user typed
    /// first. Expected: the kind switches to Open App, the app is set, and the typed title stays. Why:
    /// a dropped app makes an app button, and the title the user typed is kept.
    @Test("a dropped app switches the kind to Open App and keeps the typed title")
    func droppedAppSwitchesKind() {
        var draft = ButtonDraft(type: .openWebsite)
        draft.setTitle("My Browser")
        let chosen = draft.chooseApp(Self.safari)
        #expect(chosen)
        #expect(draft.type == .openApp)
        #expect(draft.appURL == Self.safari)
        #expect(draft.title == "My Browser")
    }

    /// Input: a 30 character title typed, and an app whose name is longer than 24 characters. Expected: the
    /// typed title is held to 24 characters and the made button's title is 24 characters; the filled title of
    /// the long app is cut to 24 too. Why: a title takes at most 24 characters, the limit a group name has,
    /// and the bar cuts nothing more.
    @Test("a title is held to 24 characters, typed or filled")
    func titleIsCutToTwentyFour() throws {
        var typed = ButtonDraft()
        typed.setTitle(String(repeating: "T", count: 30))
        #expect(typed.title.count == 24)
        var long = ButtonDraft()
        let longApp = URL(fileURLWithPath: "/Applications/Some Very Long Application Name Here.app")
        let chosen = long.chooseApp(longApp)
        #expect(chosen)
        #expect(long.title == "Some Very Long Applicati")
        let item = try #require(long.item(id: "button-long"))
        #expect(item.title.count == 24)
    }

    /// Input: a title pasted with a line break in the middle, "Dev\nTools". Expected: the title holds
    /// "DevTools", one line. Why: a button title is one line, so a pasted break is removed rather than shown.
    @Test("a line break in a pasted title is removed")
    func lineBreakIsRemoved() {
        var draft = ButtonDraft()
        draft.setTitle("Dev\nTools")
        #expect(draft.title == "DevTools")
    }

    /// Input: a title pasted with a Unicode line separator (U+2028) in the middle: "Dev", U+2028, "Tools".
    /// Expected: the title holds "DevTools", one line. Why: a line separator breaks a button title the way a
    /// line break does, so it is removed on paste too.
    @Test("a Unicode line separator in a pasted title is removed")
    func lineSeparatorIsRemoved() {
        var draft = ButtonDraft()
        draft.setTitle("Dev\u{2028}Tools")
        #expect(draft.title == "DevTools")
    }

    /// Input: a pasted title with a Unicode paragraph separator (U+2029) between "Dev" and "Tools".
    /// Expected: the title holds "DevTools", one line. Why: like a line break, the separator breaks the
    /// title onto a second line, so it is removed on paste too.
    @Test("a Unicode paragraph separator in a pasted title is removed")
    func paragraphSeparatorIsRemoved() {
        var draft = ButtonDraft()
        draft.setTitle("Dev\u{2029}Tools")
        #expect(draft.title == "DevTools")
    }

    /// Input: the title "Save " typed with a trailing space, on a draft with Safari chosen. Expected: the
    /// field keeps "Save " as typed, and the made button's title is "Save" with no spaces at the edges. Why:
    /// a trailing space typed mid-word must not be taken away while the user types, and the stored title has
    /// no edge spaces.
    @Test("typed spaces stay in the field, and the made title has none at the edges")
    func typedSpacesStayUntilTheButtonIsMade() throws {
        var draft = ButtonDraft()
        draft.chooseApp(Self.safari)
        draft.setTitle("Save ")
        #expect(draft.title == "Save ")
        let item = try #require(draft.item(id: "button-save"))
        #expect(item.title == "Save")
    }

    /// Input: a typed title that is empty, on a draft with Safari chosen. Expected: the note "Enter a
    /// title.", and Add is not allowed. Why: once the target is complete, the one thing missing is the title,
    /// and the note says so.
    @Test("an empty title with a complete target gives the title note")
    func emptyTitleGivesTheTitleNote() {
        var draft = ButtonDraft()
        draft.chooseApp(Self.safari)
        draft.setTitle("")
        #expect(draft.note == ButtonDraft.titleNote)
        #expect(!draft.canAdd)
    }

    /// Input: a web address without a scheme, "github.com", on a new Open Website kind. Expected: the title
    /// "github.com", the globe icon, Add allowed, and the item opens https://github.com.
    /// Why: a typed address fills the title with its host, and the kind's own icon.
    @Test("a web address without a scheme fills the title and the globe, and opens https")
    func webAddressFillsTitleAndIcon() throws {
        var draft = ButtonDraft(type: .openWebsite)
        draft.setWebsite("github.com")
        #expect(draft.title == "github.com")
        #expect(draft.icon == .symbol("globe"))
        #expect(draft.canAdd)
        let item = try #require(draft.item(id: "button-github-com"))
        let github = try #require(URL(string: "https://github.com"))
        #expect(item.kind == .button(.openURL(github)))
    }

    /// Input: the addresses "file:///etc", and "javascript:x" typed on Open Website. Expected: each gives the
    /// web address note, Add is not allowed, and the title is not filled. Why: a refused
    /// address is shown at once, and an address that cannot open anything fills no title.
    @Test("a refused web address gives the web address note and no Add")
    func refusedAddressGivesTheNote() {
        for text in ["file:///etc", "javascript:x"] {
            var draft = ButtonDraft(type: .openWebsite)
            draft.setWebsite(text)
            #expect(draft.note == ButtonDraft.websiteNote, "\(text) must show the note")
            #expect(!draft.canAdd)
            #expect(draft.title.isEmpty)
        }
    }

    /// Input: an empty address typed on Open Website, then a blank one with spaces. Expected: no note and no
    /// Add for either. Why: an empty field shows its placeholder, and a note would be noise before anything
    /// is typed.
    @Test("an empty address gives no note")
    func emptyAddressGivesNoNote() {
        var draft = ButtonDraft(type: .openWebsite)
        draft.setWebsite("")
        #expect(draft.note == nil)
        #expect(!draft.canAdd)
        draft.setWebsite("   ")
        #expect(draft.note == nil)
    }

    /// Input: the shortcut Shift-Command-P recorded on Send Shortcut. Expected: the title "⇧⌘P", the command
    /// icon, the keystroke action with that key and those modifiers, and Add allowed. Then
    /// the shortcut cleared. Expected: Add is not allowed again. Why: a recorded shortcut fills its own
    /// title, and clearing it empties the target.
    @Test("a recorded shortcut fills its title and icon, and clearing it removes the target")
    func recordedShortcutFillsTitle() throws {
        var draft = ButtonDraft(type: .sendShortcut)
        draft.setShortcut(ButtonShortcut(keyCode: 35, modifiers: [.shift, .command]))
        #expect(draft.title == "⇧⌘P")
        #expect(draft.icon == .symbol("command"))
        let item = try #require(draft.item(id: "button-p"))
        #expect(item.kind == .button(.keystroke(keyCode: 35, modifiers: [.shift, .command])))
        draft.setShortcut(nil)
        #expect(!draft.canAdd)
    }

    /// Input: the script /Users/me/bin/deploy.sh chosen on Run Script. Expected: the title "deploy" without
    /// its extension, the terminal icon, and the item runs that path. Then an empty path.
    /// Expected: Add is not allowed and no note shows. Why: a script names its button by its file, and an
    /// empty path has no script to run.
    @Test("a script fills its title and icon, and an empty path has no target")
    func scriptFillsTitleAndIcon() throws {
        var draft = ButtonDraft(type: .runScript)
        draft.setScriptPath("/Users/me/bin/deploy.sh")
        #expect(draft.title == "deploy")
        #expect(draft.icon == .symbol("terminal"))
        let item = try #require(draft.item(id: "button-deploy"))
        #expect(item.kind == .button(.runScript(path: "/Users/me/bin/deploy.sh")))
        draft.setScriptPath("")
        #expect(!draft.canAdd)
        #expect(draft.note == nil)
    }

    /// Input: a picture chosen as the icon, for an app button. Expected: the item draws the picture, with no
    /// symbol. Why: a picture is an icon of its own, and the item names the picture file.
    @Test("a picture icon is written as the picture, with no symbol")
    func pictureIconIsWrittenAsPicture() throws {
        var draft = ButtonDraft()
        draft.chooseApp(Self.safari)
        draft.setIcon(.picture("button-safari-1a2b3c4d.png"))
        let item = try #require(draft.item(id: "button-safari"))
        #expect(item.image == .picture("button-safari-1a2b3c4d.png"))
        #expect(item.symbol == nil)
    }

    /// Input: each icon kind with the colour red set, on an otherwise complete button. Expected: the colour
    /// reaches the item only for the symbol icon; the app icon, the picture and no icon give an item with no
    /// colour. Why: a colour without a symbol is dropped when the file is written, so the draft never makes
    /// such an item.
    @Test("a symbol colour reaches the item only with a symbol")
    func colourReachesOnlyASymbol() throws {
        let icons: [ButtonIcon] = [.noIcon, .symbol("star"), .appIcon, .picture("button-x-1a2b3c4d.png")]
        for icon in icons {
            var draft = ButtonDraft()
            draft.chooseApp(Self.safari)
            draft.setIcon(icon)
            draft.setSymbolColor(Self.red)
            let item = try #require(draft.item(id: "button-safari"))
            #expect(item.symbolColor == (icon == .symbol("star") ? Self.red : nil), "icon \(icon)")
            #expect(
                item.symbolColor == nil || item.symbol != nil, "icon \(icon) must not keep a colour alone")
        }
    }

    /// Input: the title "GitHub" typed. Expected: the base id "button-github". Why: the id a new button gets
    /// comes from its title; the session makes it unique.
    @Test("the base id comes from the trimmed title")
    func baseIDComesFromTheTitle() {
        var draft = ButtonDraft(type: .openWebsite)
        draft.setTitle("  GitHub  ")
        #expect(draft.baseID == "button-github")
    }
}
