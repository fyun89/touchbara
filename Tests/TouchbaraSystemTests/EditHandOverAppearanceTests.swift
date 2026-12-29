import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The hand-over when edit mode ends. The document goes over as a whole, the appearance with it:
/// the bar takes the draft only when the file now holds it, and the entry layout for every other exit.
@Suite("The hand-over keeps the appearance with the layout it hands over")
struct EditHandOverAppearanceTests {
    /// The layout Edit Bar started with: the default appearance, the default height and the prebuilt groups.
    private let entry = ConfigDocument(groups: PrebuiltGroups.all)

    /// A red classic bar at half opacity. It differs from `Appearance.defaults` by colour and by opacity.
    private let changedAppearance = Appearance(
        style: .classic,
        classicColor: HexColor(red: 200, green: 40, blue: 40),
        classicOpacity: 0.5,
        glassTint: nil,
        labels: true)

    /// The draft: the entry with only the appearance changed, the same groups and the same height.
    private var draft: ConfigDocument {
        ConfigDocument(appearance: changedAppearance, groups: PrebuiltGroups.all)
    }

    private let beside = URL(fileURLWithPath: "/Support/Touchbara/config.draft.json")

    @Test("a written draft hands over its appearance with the layout")
    func writtenDraftHandsOverItsAppearance() {
        // Input: a save that wrote the draft over the file. Expected: the draft, appearance and all. Why: the
        // file now holds the draft, so the bar and the file show the same red bar.
        #expect(entry.appearance != draft.appearance)
        let result = EditHandOver.layout(after: .written, draft: draft, entry: entry)
        #expect(result.appearance == changedAppearance)
        #expect(result == draft)
    }

    @Test("an unchanged draft hands over its appearance, since the file already holds it")
    func unchangedDraftHandsOverItsAppearance() {
        // Input: a save that wrote nothing, because the draft equals the loaded config. Expected: the draft
        // and its appearance. Why: the file holds this layout already, so the bar matches the file.
        #expect(entry.appearance != draft.appearance)
        let result = EditHandOver.layout(after: .unchanged, draft: draft, entry: entry)
        #expect(result.appearance == changedAppearance)
        #expect(result == draft)
    }

    @Test("a draft written beside the file hands over the entry appearance, not the draft's")
    func draftBesideTheFileKeepsTheEntryAppearance() {
        // Input: the file changed on disk, so the draft went beside it and the file did not change.
        // Expected: the entry appearance, and the draft's red bar left behind. Why: the bar matches the file
        // and the file still holds the entry layout.
        #expect(entry.appearance != draft.appearance)
        let outcome = EditSaveOutcome.draftWritten(.fileChanged, draft: beside)
        let result = EditHandOver.layout(after: outcome, draft: draft, entry: entry)
        #expect(result.appearance == Appearance.defaults)
        #expect(result.appearance == entry.appearance)
        #expect(result.appearance != changedAppearance)
        #expect(result == entry)
    }

    @Test("a failed save hands over the entry appearance, not the draft's")
    func failedSaveKeepsTheEntryAppearance() {
        // Input: nothing could be written. Expected: the entry appearance, and no red bar.
        // Why: the file holds the entry layout, so the bar shows what the file shows.
        #expect(entry.appearance != draft.appearance)
        let outcome = EditSaveOutcome.failed(message: "Could not save config.json.")
        let result = EditHandOver.layout(after: outcome, draft: draft, entry: entry)
        #expect(result.appearance == Appearance.defaults)
        #expect(result.appearance == entry.appearance)
        #expect(result.appearance != changedAppearance)
        #expect(result == entry)
    }

    @Test("with no save, the hand-over keeps the entry appearance")
    func noSaveKeepsTheEntryAppearance() {
        // Input: Esc or Discard, so there is no outcome. Expected: the entry appearance and the entry layout.
        // Why: nothing was written, so the bar keeps the look the file describes.
        #expect(entry.appearance != draft.appearance)
        let result = EditHandOver.layout(after: nil, draft: draft, entry: entry)
        #expect(result.appearance == Appearance.defaults)
        #expect(result.appearance == entry.appearance)
        #expect(result.appearance != changedAppearance)
        #expect(result == entry)
    }
}
