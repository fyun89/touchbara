import Foundation
import Testing

@testable import TouchbaraCore

/// The Hidden heading each kind of entry is listed under. The rule reads what an entry does, never where it
/// came from, so a built-in and a user button that do the same thing share one heading.
@Suite("Hidden section rule")
struct HiddenSectionTests {
    /// Input: a spacer, a keystroke button, a media key button, a slider and a toggle. Expected: Spacers for the
    /// spacer and Keyboard for each of the other four. Why: spacers have a heading of their own, and keys and top-row
    /// controls share the Keyboard heading whatever they press or set.
    @Test("spacers, keys, media keys, sliders and toggles are listed under their headings")
    func keysAndControlsAreListedUnderKeyboard() {
        let keystroke = BarItem(
            id: "esc", kind: .button(.keystroke(keyCode: 53, modifiers: [])), title: "Esc")
        let mediaKey = BarItem(id: "previous", kind: .button(.mediaKey(.previous)), symbol: "backward.fill")
        let slider = BarItem(id: "volume", kind: .slider(.outputVolume), symbol: "speaker.wave.2.fill")
        let toggle = BarItem(id: "mute", kind: .toggle(.outputMute), title: "Mute")
        #expect(HiddenSection.of(EditFixtures.spacer("spacer")) == .spacers)
        #expect(HiddenSection.of(keystroke) == .keyboard)
        #expect(HiddenSection.of(mediaKey) == .keyboard)
        #expect(HiddenSection.of(slider) == .keyboard)
        #expect(HiddenSection.of(toggle) == .keyboard)
    }

    /// Input: a button that opens "/Applications/Safari.app" and one that opens "/Applications/Some Tool.APP" in
    /// capitals. Expected: Apps for both, and `appURL(of:)` gives back the file URL of the Safari app. Why: an app
    /// bundle is listed under Apps whichever way its extension is written, since macOS folders do not tell the case
    /// apart.
    @Test("a button that opens an app bundle is listed under Apps, whatever the case of its extension")
    func appButtonsAreListedUnderApps() {
        let safari = openButton("safari", "file:///Applications/Safari.app")
        let tool = openButton("tool", "file:///Applications/Some%20Tool.APP")
        #expect(HiddenSection.of(safari) == .apps)
        #expect(HiddenSection.of(tool) == .apps)
        #expect(HiddenSection.appURL(of: safari) == URL(string: "file:///Applications/Safari.app"))
    }

    /// Input: a button that opens "https://github.com", one that opens "/Users/me/notes.txt", one that opens
    /// "/Users/me/Old.appx" (not a bundle), a switch-group button, a typed-text button and a script button.
    /// Expected: Custom for each, and no app URL for any of them. Why: Keyboard and Apps take only keys and app
    /// bundles, so everything else waits under Custom and none is lost.
    @Test("websites, plain files, group switches, typed text and scripts are listed under Custom")
    func otherActionsAreListedUnderCustom() {
        let items = [
            BarItem(id: "github", kind: .button(.openURL(URL(string: "https://github.com")!))),
            BarItem(id: "notes", kind: .button(.openURL(URL(fileURLWithPath: "/Users/me/notes.txt")))),
            BarItem(id: "old", kind: .button(.openURL(URL(fileURLWithPath: "/Users/me/Old.appx")))),
            BarItem(id: "group", kind: .button(.switchGroup(GroupID("coding")!))),
            BarItem(id: "typed", kind: .button(.typeText("Approve"))),
            BarItem(id: "script", kind: .button(.runScript(path: "/Users/me/bin/deploy.sh")))
        ]
        #expect(items.allSatisfy { HiddenSection.of($0) == .custom })
        #expect(items.allSatisfy { HiddenSection.appURL(of: $0) == nil })
    }

    /// Input: the four sections in declaration order. Expected: the headings "Spacers", "Keyboard", "Custom"
    /// and "Apps", in that order and with those words. Why: the list draws its headings in this order, and
    /// each heading carries the words the user reads.
    @Test("the four headings come in draw order, with the words the user reads")
    func headingsAreInDrawOrder() {
        #expect(HiddenSection.allCases == [.spacers, .keyboard, .custom, .apps])
        #expect(HiddenSection.allCases.map(\.heading) == ["Spacers", "Keyboard", "Custom", "Apps"])
        #expect(HiddenSection.spacers < HiddenSection.apps)
    }

    /// Input: a spacer and a button that opens "https://github.com". Expected: no app URL for either. Why: the merge
    /// and the detail text read the app an item opens from this answer, so only an app file gives one.
    @Test("only a button that opens an app file has an app URL")
    func appURLIsNilForSpacersAndWebsites() {
        #expect(HiddenSection.appURL(of: EditFixtures.spacer("spacer")) == nil)
        #expect(HiddenSection.appURL(of: openButton("github", "https://github.com")) == nil)
    }
}

/// A button that opens the URL `url`, with the id `id`.
private func openButton(_ id: String, _ url: String) -> BarItem {
    BarItem(id: id, kind: .button(.openURL(URL(string: url)!)))
}
