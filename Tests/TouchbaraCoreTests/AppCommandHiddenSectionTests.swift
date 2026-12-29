import Foundation
import Testing

@testable import TouchbaraCore

/// The Hidden heading of a button that runs an app's command.
@Suite("Hidden heading of an app command button")
struct AppCommandHiddenSectionTests {
    /// Input: a placed app command button for app.herdr.split-right. Expected: the Custom heading, and no app file
    /// URL. Why: an app command is neither a key nor an Open App button, so it takes the heading of the other actions
    /// and is never listed with Keyboard or Apps.
    @Test("an app command button is listed under Custom")
    func appCommandIsListedUnderCustom() {
        let item = BarItem(
            id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")),
            title: "Split Right")
        #expect(HiddenSection.of(item) == .custom)
        #expect(HiddenSection.appURL(of: item) == nil)
    }
}
