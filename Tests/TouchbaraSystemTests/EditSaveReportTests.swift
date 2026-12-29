import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("What edit mode does after a save")
struct EditSaveReportTests {
    static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")
    static let draft = URL(fileURLWithPath: "/Support/Touchbara/config.draft.json")
    static let numberedDraft = URL(fileURLWithPath: "/Support/Touchbara/config.draft-2.json")
    static let failure = "Could not save config.json, and the draft could not be written beside it."

    @Test("a written or unchanged save leaves with no note")
    func cleanSaveLeaves() {
        #expect(EditSaveReport.after(.written, fileURL: Self.file, stayOnFailure: true) == .leave(note: nil))
        #expect(
            EditSaveReport.after(.unchanged, fileURL: Self.file, stayOnFailure: true) == .leave(note: nil))
    }

    @Test("a draft written beside the file leaves, and the note names the draft and the reason")
    func draftLeavesWithNote() throws {
        let cases: [(DraftReason, String)] = [
            (.fileChanged, "changed on disk"),
            (.writeFailed, "could not be written"),
            (.readFailed, "could not be read")
        ]
        for (reason, phrase) in cases {
            let report = EditSaveReport.after(
                .draftWritten(reason, draft: Self.draft), fileURL: Self.file, stayOnFailure: true)
            guard case .leave(let note) = report else {
                Issue.record("a draft must leave edit mode, got \(report)")
                continue
            }
            let text = try #require(note)
            #expect(text.contains("config.draft.json"))
            #expect(text.contains(phrase))
            #expect(text.contains("config.json was not changed"))
        }
    }

    @Test(
        "the draft note names the file Core wrote, which is config.draft-2.json when config.draft.json was taken"
    )
    func draftNoteNamesTheWrittenFile() throws {
        // Input: Core wrote the draft to config.draft-2.json. Expected: the note names that file, and not
        // config.draft.json, which the draft did not go to.
        let report = EditSaveReport.after(
            .draftWritten(.fileChanged, draft: Self.numberedDraft), fileURL: Self.file, stayOnFailure: true)
        guard case .leave(let note) = report else {
            Issue.record("a draft must leave edit mode, got \(report)")
            return
        }
        let text = try #require(note)
        #expect(text.contains("config.draft-2.json"))
        #expect(!text.contains("config.draft.json"))
    }

    @Test("a failed save on Done stays open and shows the reason")
    func failedSaveStaysOpen() {
        let report = EditSaveReport.after(
            .failed(message: Self.failure), fileURL: Self.file, stayOnFailure: true)
        #expect(report == .stay(message: Self.failure))
    }

    @Test("a failed save on quit or full screen cannot wait, so it leaves and keeps the reason as the note")
    func failedSaveLeavesWithReason() {
        let report = EditSaveReport.after(
            .failed(message: Self.failure), fileURL: Self.file, stayOnFailure: false)
        #expect(report == .leave(note: Self.failure))
    }
}
