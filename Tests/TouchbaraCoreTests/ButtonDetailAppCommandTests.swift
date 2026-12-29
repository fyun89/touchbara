import Foundation
import Testing

@testable import TouchbaraCore

/// The detail a Settings row shows for a button that runs an app's command: the same words as its tooltip, the
/// button's help and the app it works in.
@Suite("Detail of an app command button")
struct ButtonDetailAppCommandTests {
    /// Input: a placed app command button for app.herdr.split-right. Expected: the detail "Split side by side in
    /// Herdr". Why: the Settings row says what the button does and in which app, in the same words as its tooltip.
    @Test("the detail reads the preset's help and its app")
    func detailNamesHelpAndApp() {
        let item = BarItem(
            id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")),
            title: "Split Right")
        #expect(ButtonDetail.text(for: item) == "Split side by side in Herdr")
    }

    /// Input: an app command button that names no preset button ("app.herdr.missing"), and one that names a Chrome
    /// button ("app.chrome.back"). Expected: nil for the unknown id, so the kind word stands, and "Go back in Chrome"
    /// for the Chrome one. Why: a hand-edited reference still shows the words of the button it names, and an unknown
    /// one keeps the plain kind word instead of an invented detail.
    @Test("an unknown button id keeps the kind word, and a Chrome reference shows Chrome's words")
    func unknownIDHasNoDetailAndChromeIsNamed() {
        let unknown = BarItem(
            id: "button-missing", kind: .button(.appCommand(button: "app.herdr.missing")), title: "Missing")
        let chrome = BarItem(
            id: "button-back", kind: .button(.appCommand(button: "app.chrome.back")), title: "Back")
        #expect(ButtonDetail.text(for: unknown) == nil)
        #expect(ButtonDetail.text(for: chrome) == "Go back in Chrome")
    }
}
