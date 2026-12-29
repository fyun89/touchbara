import Testing

@testable import TouchbaraCore

/// The words and the starting icons of the two macro kinds, which the Type pop-up shows. Each kind starts with its own
/// icon until the user picks another, as the other kinds do.
@Suite("Macro button kinds")
struct ButtonTypeMacroKindsTests {
    /// Input: the titles of Type Text and Run Steps. Expected: "Type Text" and "Run Steps". Why: the pop-up shows
    /// these two names, in these words, for the two macro kinds.
    @Test("the macro kinds have their names")
    func macroKindsHaveTheirNames() {
        #expect(ButtonType.typeText.title == "Type Text")
        #expect(ButtonType.runSteps.title == "Run Steps")
    }

    /// Input: the default icon of Type Text and of Run Steps. Expected: the symbols text.cursor and play.rectangle.
    /// Why: a new macro button shows what it does until the user picks another icon.
    @Test("the macro kinds start with their own icons")
    func macroKindsStartWithTheirIcons() {
        #expect(ButtonType.typeText.defaultIcon == .symbol("text.cursor"))
        #expect(ButtonType.runSteps.defaultIcon == .symbol("play.rectangle"))
    }
}
