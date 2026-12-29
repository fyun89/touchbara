import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The notice a save raises when it did not reach config.json. Edit Bar and the Functions tab raise it
/// through this one rule, so the words and the cases cannot drift apart.
@Suite("The notice a save raises when it did not reach config.json")
struct EditSaveNoticeTests {
    /// The draft file a save wrote beside config.json, in the folder of the config file.
    private static let draft = URL(fileURLWithPath: "/Support/Touchbara/config.draft.json")

    /// Input: a save whose write failed, with its message. Expected: the failed-write notice with the plain reason the
    /// menu and the tab have always shown. Why: a write that failed leaves the changes nowhere on disk, so the user is
    /// told that.
    @Test("a failed save raises the failed-write notice with its plain reason")
    func failedSaveRaisesTheFailedWriteNotice() {
        let issue = EditSaveNotice.issue(for: .failed(message: "Could not write the file."))
        #expect(issue == .failedWrite(reason: "the changes could not be written"))
    }

    /// Input: a save that wrote a draft beside config.json because the file changed, with the draft's full
    /// path. Expected: the saved-to-draft notice with the reason and the draft's file name only, never its
    /// folder. Why: a notice names the file and never a folder path.
    @Test("a draft written in place of the file raises the saved-to-draft notice with the draft's name only")
    func draftRaisesTheSavedToDraftNotice() {
        let issue = EditSaveNotice.issue(for: .draftWritten(.fileChanged, draft: Self.draft))
        #expect(issue == .savedToDraft(.fileChanged, draftName: "config.draft.json"))
    }

    /// Input: a save that wrote config.json, and one that had nothing to write. Expected: no notice in either case.
    /// Why: a save that reached the file, or that had no change, leaves nothing for the user to be told.
    @Test("a save that wrote the file or had nothing to write raises no notice")
    func writtenAndUnchangedRaiseNothing() {
        #expect(EditSaveNotice.issue(for: .written) == nil)
        #expect(EditSaveNotice.issue(for: .unchanged) == nil)
    }
}
