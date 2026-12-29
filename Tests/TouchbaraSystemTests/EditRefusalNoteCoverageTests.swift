import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The note the edit popup shows when the bar refuses an insert or a move. The popup shows
/// the note as the whole message, so every refusal needs words of its own: reusing another case's text gives
/// the wrong reason.
@Suite("Every refusal has its own note")
struct EditRefusalNoteCoverageTests {
    @Test("every refusal has a note with words in it")
    func everyRefusalHasWords() {
        // Input: every refusal in EditRefusal.allCases, so a new case with no note is covered here too.
        // Expected: a note that is not empty and not only spaces. Why: the popup shows the note as the whole
        // message, so an empty note leaves the user with a refusal and no reason for it.
        for reason in EditRefusal.allCases {
            let text = EditRefusalNote.text(for: reason)
            let shown = text.trimmingCharacters(in: .whitespacesAndNewlines)
            #expect(!text.isEmpty, "\(reason) has no note")
            #expect(!shown.isEmpty, "\(reason) has a note of nothing but spaces")
        }
    }

    @Test("no two refusals share a note")
    func noTwoRefusalsShareANote() {
        // Input: the notes of all four refusals, compared with each other. Expected: four different notes,
        // no case reusing another case's text. Why: a case that fell through to another case's text tells the
        // user the wrong reason, which is worse than no note.
        #expect(!EditRefusal.allCases.isEmpty)
        let reasons = EditRefusal.allCases
        let notes = reasons.map { EditRefusalNote.text(for: $0) }
        #expect(Set(notes).count == notes.count)
        for i in notes.indices {
            for j in notes.indices where j > i {
                #expect(notes[i] != notes[j], "\(reasons[i]) and \(reasons[j]) share a note")
            }
        }
    }
}
