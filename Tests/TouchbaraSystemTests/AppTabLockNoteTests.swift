import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The note a refused edit of a locked app tab shows is the one lock sentence, whichever kind of edit was
/// refused.
@Suite("A refused edit of a locked app tab shows the lock sentence")
struct AppTabLockNoteTests {
    // Input: the lock reason of a group edit, and the lock reason of an edit of the tab's buttons. Expected: both
    // notes are the same sentence, and the sentence names the sixteen group limit. Why: one sentence gives one
    // reason, so the group controls and the button controls say the same thing about a locked tab.
    @Test("a locked group edit and a locked button edit show the same lock sentence")
    func lockSentenceIsShownForGroupAndButtonEdits() {
        let sentence = EditRefusalNote.text(for: .appTabLocked)
        #expect(GroupRefusalNote.text(for: .appTabLocked) == sentence)
        #expect(sentence.contains("All \(GroupLimits.countRange.upperBound) groups are in use"))
    }
}
