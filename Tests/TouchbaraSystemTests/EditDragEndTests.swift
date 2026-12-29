import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("What a drag leaves in the draft when it ends")
struct EditDragEndTests {
    private func button(_ id: String) -> BarItem {
        BarItem(id: id, kind: .button(.mediaKey(.previous)), symbol: "backward.fill", width: .fixed(60))
    }

    /// A function keys group with two buttons, beside the media keys group, on a 1000 pt bar. The implicit switch is
    /// not an item, so the group holds no switch.
    private func start() throws -> EditSession {
        let functionKeys = BarGroup(
            id: PrebuiltGroups.functionKeys.id, name: PrebuiltGroups.functionKeys.name,
            items: [button("a"), button("b")])
        let config = ConfigDocument(barHeight: 30, groups: [functionKeys, PrebuiltGroups.mediaKeys])
        return try #require(EditSession(config: config, layer: functionKeys.id, barWidth: 1000))
    }

    @Test("a drop that landed keeps the draft it made")
    func landedDropIsKept() throws {
        // Input: a drop that placed the item, giving a draft at a 900 pt bar. Expected: that landed draft is kept.
        let before = try start()
        var landed = before
        landed.setBarWidth(900)
        #expect(EditDragEnd.draft(start: before, landing: .placed(landed)) == landed)
    }

    @Test("a refused drop puts back the draft from before the drag")
    func refusedDropRestoresStart() throws {
        // Input: a drop the bar refused. Expected: the draft from before the drag, unchanged.
        let before = try start()
        #expect(EditDragEnd.draft(start: before, landing: .refused(.barFull)) == before)
    }

    @Test("a drag that ended without a drop puts back the draft from before the drag")
    func dragWithoutDropRestoresStart() throws {
        // Input: a drag that left the bar or was cancelled, so no drop happened. Expected: the draft from before it.
        let before = try start()
        #expect(EditDragEnd.draft(start: before, landing: nil) == before)
    }

    @Test("a drop the bar refused keeps its refusal note in the popup")
    func refusedDropKeepsNote() {
        // Input: a drop the bar refused as full. Expected: the full bar note, so the popup says why it was refused.
        let note = EditDragEnd.note(afterLanding: .refused(.barFull))
        #expect(note == "The bar is full. Remove an item to make room.")
    }

    @Test("a drop that landed leaves no refusal note")
    func landedDropHasNoNote() throws {
        // Input: a drop that placed the item. Expected: no note, so a note from the hover over the bar is cleared.
        let before = try start()
        #expect(EditDragEnd.note(afterLanding: .placed(before)) == nil)
    }

    @Test("a drag that left the bar or ended with no drop clears the hover's refusal note")
    func dragWithoutDropHasNoNote() {
        // Input: a drag that left the bar or ended with no drop. Expected: no note, so the hover's note ends.
        #expect(EditDragEnd.note(afterLanding: nil) == nil)
    }
}
