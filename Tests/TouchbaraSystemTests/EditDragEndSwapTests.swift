import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// What a drag leaves in the draft and in the popup when a swap lands. A swap is a landing like a
/// place, so the draft the swap made is what the drag leaves, and no refusal note comes with it.
@Suite("What a drag leaves in the draft when a swap lands")
struct EditDragEndSwapTests {
    private func button(_ id: String) -> BarItem {
        BarItem(id: id, kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(60))
    }

    /// A function-keys group with two buttons, beside the media-keys group, on a 1000 point bar. The
    /// group switch the bar draws with two groups is not an item, so the group holds no switch of its
    /// own.
    private func start() throws -> EditSession {
        let functionKeys = BarGroup(
            id: PrebuiltGroups.functionKeys.id, name: PrebuiltGroups.functionKeys.name,
            items: [button("a"), button("b")])
        let config = ConfigDocument(barHeight: 30, groups: [functionKeys, PrebuiltGroups.mediaKeys])
        return try #require(EditSession(config: config, layer: functionKeys.id, barWidth: 1000))
    }

    @Test("a drop that swapped a tile keeps the draft the swap made")
    func swappedDropIsKept() throws {
        // Input: a drop that swapped the tile it landed on, giving a draft at a 900 point bar while
        // the draft from before the drag is at 1000. Expected: the swapped draft, the one at 900
        // points. Why: a swap is a landing like a place, so the draft it made is what the drag leaves,
        // and not the draft from before the drag.
        let before = try start()
        var landed = before
        landed.setBarWidth(900)
        #expect(EditDragEnd.draft(start: before, landing: .swapped(landed, target: "a")) == landed)
        #expect(EditDragEnd.draft(start: before, landing: .swapped(landed, target: "a")) != before)
    }

    @Test("a drop that swapped a tile leaves no refusal note")
    func swappedDropHasNoNote() throws {
        // Input: a drop that swapped the tile it landed on. Expected: no note, so the note a hover
        // showed over the bar is cleared, as a drop that placed an item leaves none.
        let before = try start()
        #expect(EditDragEnd.note(afterLanding: .swapped(before, target: "a")) == nil)
    }
}
