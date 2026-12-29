import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("Which layout the bar takes when edit mode ends")
struct EditHandOverTests {
    private let entry = ConfigDocument(barHeight: 30, groups: PrebuiltGroups.all)
    /// The entry layout with one more item kept unused, so the draft differs from the entry.
    private var draft: ConfigDocument {
        let extra = BarItem(id: "extra", kind: .button(.mediaKey(.previous)), symbol: "backward.fill")
        return ConfigDocument(barHeight: 30, groups: PrebuiltGroups.all, unused: [extra])
    }
    private let beside = URL(fileURLWithPath: "/Support/Touchbara/config.draft.json")

    @Test("with no save, the bar takes the layout the file held when edit mode started")
    func noSaveTakesTheEntryLayout() {
        // Input: Esc without changes, or Discard. Expected: the entry layout, so the bar matches the file.
        #expect(EditHandOver.layout(after: nil, draft: draft, entry: entry) == entry)
    }

    @Test("a written draft is taken, since the file now holds it")
    func writtenDraftIsTaken() {
        // Input: the draft replaced the file. Expected: the draft.
        #expect(EditHandOver.layout(after: .written, draft: draft, entry: entry) == draft)
    }

    @Test("an unchanged draft is taken, since the file already holds it")
    func unchangedDraftIsTaken() {
        // Input: the draft equals the file. Expected: the draft.
        #expect(EditHandOver.layout(after: .unchanged, draft: draft, entry: entry) == draft)
    }

    @Test("a draft written beside the file leaves the bar on the entry layout, since the file did not change")
    func draftBesideTheFileKeepsTheEntryLayout() {
        // Input: the file changed on disk, so the draft went beside it. Expected: the entry layout.
        let outcome = EditSaveOutcome.draftWritten(.fileChanged, draft: beside)
        #expect(EditHandOver.layout(after: outcome, draft: draft, entry: entry) == entry)
    }

    @Test("a failed save leaves the bar on the entry layout")
    func failedSaveKeepsTheEntryLayout() {
        // Input: nothing could be written. Expected: the entry layout.
        let outcome = EditSaveOutcome.failed(message: "Could not save config.json.")
        #expect(EditHandOver.layout(after: outcome, draft: draft, entry: entry) == entry)
    }
}
