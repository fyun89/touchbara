import Testing

@testable import TouchbaraCore

/// The kinds of button the builder makes: the Type pop-up lists six kinds in this order,
/// and each kind starts with its own icon until the user picks one.
@Suite("Button types")
struct ButtonTypeTests {
    /// Input: every kind in the order the enum lists them. Expected: the titles "Open App", "Open Website",
    /// "Send Shortcut", "Type Text", "Run Steps" and "Run Script". Why: the Type pop-up shows these words in this
    /// order.
    @Test("the six kinds are listed in pop-up order with their names")
    func kindsAreListedInPopUpOrder() {
        #expect(
            ButtonType.allCases == [.openApp, .openWebsite, .sendShortcut, .typeText, .runSteps, .runScript])
        #expect(
            ButtonType.allCases.map(\.title) == [
                "Open App", "Open Website", "Send Shortcut", "Type Text", "Run Steps", "Run Script"
            ])
    }

    /// Input: the default icon of each kind. Expected: the app's own icon for Open App, and the symbols
    /// globe, command and terminal for Open Website, Send Shortcut and Run Script. Why: a new button shows
    /// what its kind does until the user picks another icon.
    @Test("each kind starts with its own icon")
    func eachKindStartsWithItsIcon() {
        #expect(ButtonType.openApp.defaultIcon == .appIcon)
        #expect(ButtonType.openWebsite.defaultIcon == .symbol("globe"))
        #expect(ButtonType.sendShortcut.defaultIcon == .symbol("command"))
        #expect(ButtonType.runScript.defaultIcon == .symbol("terminal"))
    }
}
