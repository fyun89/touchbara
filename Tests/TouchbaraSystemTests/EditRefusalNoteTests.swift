import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("The note for a refused drop")
struct EditRefusalNoteTests {
    @Test("a full bar gets the note that says how to make room")
    func fullBarGetsNote() {
        // Input: a popup item refused because the bar is full. Expected: the note the popup shows, so the user can see
        // why nothing was added.
        #expect(EditRefusalNote.text(for: .barFull) == "The bar is full. Remove an item to make room.")
    }

    @Test("every refusal has its own note, so a refused move always tells the user why")
    func everyRefusalHasANote() {
        // Input: each refusal in EditRefusal.allCases, so a new case with no note listed here fails. Expected: the
        // short note the popup shows for it.
        let expected: [EditRefusal: String] = [
            .barFull: "The bar is full. Remove an item to make room.",
            .unknownItem: "That item is no longer on the bar.",
            .invalidIndex: "That place is not on the bar.",
            .unknownGroup: "That group is no longer in the config.",
            .appCommandAlreadyPlaced: "That button is already on this group.",
            .appTabLocked:
                "All 16 groups are in use. Delete a group in Settings to change this app's buttons."
        ]
        for reason in EditRefusal.allCases {
            #expect(EditRefusalNote.text(for: reason) == expected[reason])
        }
    }
}
