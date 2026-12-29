import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("The notes for the refusals of app command buttons")
struct AppCommandRefusalNoteTests {
    @Test("a second copy of a button the group holds gets the note that says it is already there")
    func alreadyPlacedGetsNote() {
        // Input: the appCommandAlreadyPlaced refusal, a second copy of an app button in one group. Expected: the
        // note the popup shows, so the user can see why the copy was not added.
        #expect(
            EditRefusalNote.text(for: .appCommandAlreadyPlaced) == "That button is already on this group.")
    }
}
