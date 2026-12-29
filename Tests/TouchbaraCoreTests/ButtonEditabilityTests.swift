import Foundation
import Testing

@testable import TouchbaraCore

/// Which buttons the builder may change: a user-built button, not a built-in and not owned by
/// an app preset, whose action is an app file, a web address, a keystroke or a script. Built-ins, media keys
/// and everything else from a hand-edited file are not editable.
@Suite("Which buttons the builder may change")
struct ButtonEditabilityTests {
    private static let keystroke = BarAction.keystroke(keyCode: 40, modifiers: [.option, .command])
    private static let red = HexColor(red: 0xFF, green: 0x00, blue: 0x00)

    /// Input: a user keystroke button, and a user app button whose file is Google Chrome.app. Expected: both
    /// are editable. Why: the two kinds the builder makes from scratch are its own buttons.
    @Test("a user keystroke and a user app button are editable")
    func userKeystrokeAndAppAreEditable() {
        let keys = BarItem(id: "button-k", kind: .button(Self.keystroke), title: "K")
        let chrome = BarItem(
            id: "button-chrome", kind: .button(.openURL(URL(fileURLWithPath: "/Applications/Chrome.app"))),
            title: "Chrome", image: .appIcon)
        #expect(ButtonEditability.isEditable(keys))
        #expect(ButtonEditability.isEditable(chrome))
    }

    /// Input: the built-in Esc and the built-in F1, both as they ship, and the built-in Safari. Expected:
    /// none is editable. Why: a built-in is offered by the inventory, so the builder never changes one.
    @Test("built-in buttons are not editable")
    func builtInsAreNotEditable() {
        #expect(!ButtonEditability.isEditable(PrebuiltGroups.functionKeys.items[0]))
        #expect(!ButtonEditability.isEditable(PrebuiltGroups.functionKeys.items[1]))
        #expect(!ButtonEditability.isEditable(PrebuiltGroups.mediaKeys.items[6]))
    }

    /// Input: the built-in Safari with a red symbol, so it no longer matches the built-in definition.
    /// Expected: editable. Why: `EditRules.isBuiltIn` compares every field but the width, so a built-in the
    /// user recoloured is the user's own copy, and the builder may change it.
    @Test("a recoloured built-in is editable")
    func recolouredBuiltInIsEditable() {
        let safari = PrebuiltGroups.mediaKeys.items[6]
        let recoloured = BarItem(
            id: safari.id, kind: safari.kind, title: safari.title, symbol: safari.symbol,
            symbolColor: Self.red)
        #expect(ButtonEditability.isEditable(recoloured))
    }

    /// Input: a web address with https, a mail link, a local document, a media key, a group switch, a spacer,
    /// a toggle and a slider. Expected: only the web address is editable among them; the other seven are not.
    /// Why: the builder changes the actions a user builds, and every other action comes from a built-in or a
    /// hand edit.
    @Test("other actions and other kinds are not editable")
    func otherActionsAndKindsAreNotEditable() throws {
        let web = try #require(URL(string: "https://example.com"))
        let mail = try #require(URL(string: "mailto:someone@example.com"))
        let document = URL(fileURLWithPath: "/Users/me/notes.txt")
        let others: [BarItem] = [
            BarItem(id: "button-mail", kind: .button(.openURL(mail)), title: "Mail"),
            BarItem(id: "button-doc", kind: .button(.openURL(document)), title: "Notes"),
            BarItem(id: "button-media", kind: .button(.mediaKey(.playPause)), title: "Play"),
            BarItem(id: "button-switch", kind: .button(.switchGroup(GroupID("coding")!)), title: "Coding"),
            BarItem(id: "gap", kind: .spacer),
            BarItem(id: "mute", kind: .toggle(.outputMute), title: "Mute"),
            BarItem(id: "volume", kind: .slider(.outputVolume))
        ]
        #expect(others.allSatisfy { !ButtonEditability.isEditable($0) })
        #expect(
            ButtonEditability.isEditable(
                BarItem(id: "button-web", kind: .button(.openURL(web)), title: "Web")))
    }

    /// Input: a user-built Type Text button "Approve", a user-built Run Steps button with one wait step, and a Type
    /// Text button under the id "app.chrome.approve", as an app preset holds it. Expected: the two user-built
    /// buttons are editable, and the preset's is not. Why: the builder changes the text and the steps of a button the
    /// user built, and an app preset still owns its own button.
    @Test("a user-built Type Text or Run Steps button is editable, and a preset-owned one is not")
    func userBuiltMacrosAreEditableAndPresetsAreNot() {
        let typed = BarItem(id: "button-type", kind: .button(.typeText("Approve")), title: "Approve")
        let steps = BarItem(id: "button-run", kind: .button(.steps([.wait(milliseconds: 300)])), title: "Run")
        let preset = BarItem(id: "app.chrome.approve", kind: .button(.typeText("Approve")), title: "Approve")
        #expect(ButtonEditability.isEditable(typed))
        #expect(ButtonEditability.isEditable(steps))
        #expect(!ButtonEditability.isEditable(preset))
    }

    /// Input: a keystroke whose id starts with "app.", as an app preset holds it. Expected: not editable.
    /// Why: the app presets own their buttons, and the builder never changes a preset.
    @Test("a preset-owned button is not editable")
    func presetOwnedButtonIsNotEditable() {
        let preset = BarItem(id: "app.chrome.new-tab", kind: .button(Self.keystroke), title: "New Tab")
        #expect(!ButtonEditability.isEditable(preset))
    }

    /// Input: a script button with a path. Expected: editable. Why: a script the user chose is a button the
    /// builder may change, the fourth kind of the Type pop-up.
    @Test("a script button is editable")
    func scriptButtonIsEditable() {
        let script = BarItem(
            id: "button-deploy", kind: .button(.runScript(path: "/Users/me/bin/deploy.sh")), title: "deploy")
        #expect(ButtonEditability.isEditable(script))
    }

    /// Input: the URLs of Safari.app, of a document ending .app in the web, and of a web address. Expected:
    /// the app file is an app file, the web link is not, and the web address is a web address only. Why: an
    /// app is a file URL whose name ends in .app, and a web address has the http or https scheme.
    @Test("app files and web addresses are told apart by their URL")
    func appFilesAndWebAddressesAreToldApart() throws {
        let app = URL(fileURLWithPath: "/Applications/Safari.app")
        let webApp = try #require(URL(string: "https://example.com/Notes.app"))
        let web = try #require(URL(string: "https://example.com"))
        #expect(ButtonEditability.isAppFile(app))
        #expect(!ButtonEditability.isAppFile(webApp))
        #expect(ButtonEditability.isWebAddress(web))
        #expect(!ButtonEditability.isWebAddress(app))
    }
}
