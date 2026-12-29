import Testing

@testable import TouchbaraSystem

/// The line the popup shows while a tile dragged over the bar would swap with a button. The name is the
/// button's title, or else the help the bar gives it.
@Suite("The line the popup shows over a button that a swap would replace")
struct EditSwapNoteTests {
    /// Input: the name "Back". Expected: "Release to swap with Back.". Why: the line says what releasing will do, by
    /// the name the button shows.
    @Test("the line names the button the tile would replace")
    func theLineNamesTheButton() {
        #expect(EditSwapNote.line(for: "Back") == "Release to swap with Back.")
    }

    /// Input: no name, since the button has neither a title nor a help. Expected: "Release to swap with this button.".
    /// Why: a swap still needs a line, and the line must never show an empty name.
    @Test("a button with no name is called this button")
    func aButtonWithNoNameIsCalledThisButton() {
        #expect(EditSwapNote.line(for: nil) == "Release to swap with this button.")
    }

    /// Input: an empty name. Expected: the same line as for no name. Why: an empty name is no name, so the line never
    /// reads "Release to swap with ." .
    @Test("an empty name is no name")
    func anEmptyNameIsCalledThisButton() {
        #expect(EditSwapNote.line(for: "") == "Release to swap with this button.")
    }
}
