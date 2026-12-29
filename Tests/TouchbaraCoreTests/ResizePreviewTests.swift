import CoreGraphics
import Testing

@testable import TouchbaraCore

/// What a resize drag shows of its draft: the draft as it began, with the item resized to the units
/// the drag answers. The answer that is the units the item started with shows the draft as it began,
/// which restores the item's own width. These tests pin that restore, the widest width the bar takes
/// and the bar-full refusal it cuts a drag with, narrowing that is never refused, the kind's range, a
/// start outside the range, the ids that are no item of the shown group, and a pointer value that is not
/// a number. A preview is worked out from the draft as the drag began and never from the last movement,
/// so the answer does not depend on the path the pointer took.
@Suite("What a resize drag shows of the draft")
struct ResizePreviewTests {
    /// An Auto button: no width of its own, so it takes the 60 point default, which is 3 units.
    static func autoButton(_ id: String) -> BarItem {
        BarItem(id: id, kind: .button(.keystroke(keyCode: 0, modifiers: [])))
    }

    /// A session on the function-key group of a config that holds `items`, at `width`. The config has two groups, so
    /// the 148 point group switch is counted in every fit check, as on a real bar.
    static func session(_ items: [BarItem], width: CGFloat) throws -> EditSession {
        try EditFixtures.session(EditFixtures.config(functionKeys: items), width: width)
    }

    /// The item `id` of the shown group of `session`, or a failed test when the shown group holds no such item.
    static func item(_ id: String, in session: EditSession) throws -> BarItem {
        try #require(session.items.first { $0.id == id }, "the shown group has no item '\(id)'")
    }

    /// The preview of a drag of `movement` points that began on `start`, for the item `id`, or a failed test when
    /// the shown group holds no such item.
    static func preview(_ movement: CGFloat, on start: EditSession, _ id: String) throws -> ResizePreview {
        try #require(
            ResizePreview.after(movedBy: movement, from: start, id: id), "the shown group has no item '\(id)'"
        )
    }

    @Test("a drag that answers the units the item starts with shows the draft as it began")
    func answerTheStartUnitsShowsTheStartDraft() throws {
        // Input: an Auto button, which is 3 units, on a 1000 point bar, dragged 0, 10 and -10 points. Every answer
        // rounds to 3 units. Expected: each preview is the draft as it began, with no refusal. Why: a drag that does
        // not reach a unit changes nothing, so the draft stays clean and Done and Esc see no change.
        let start = try Self.session([Self.autoButton("auto")], width: 1000)
        for movement in [CGFloat(0), 10, -10] {
            let preview = try Self.preview(movement, on: start, "auto")
            #expect(preview.draft == start, "a drag of \(movement) points")
            #expect(preview.refusal == nil, "a drag of \(movement) points")
        }
    }

    @Test("a drag back to the start units leaves an Auto item Auto")
    func backToTheStartUnitsKeepsAuto() throws {
        // Input: an Auto button dragged 0 points, which answers its own 3 units. Expected: the item keeps no explicit
        // width, so it stays Auto and follows its kind's default. Why: a drag that ends where it began must not turn
        // an Auto item into a hand-set one; the restored width is the item's original width.
        let start = try Self.session([Self.autoButton("auto")], width: 1000)
        let preview = try Self.preview(0, on: start, "auto")
        let auto = try Self.item("auto", in: preview.draft)
        #expect(auto.explicitWidth == nil)
    }

    @Test("a hand-set width off the grid keeps its exact points when the drag answers its own units")
    func offGridWidthKeepsItsPoints() throws {
        // Input: a button hand-set to 40 points, which reads as 2 units (38 points), dragged 5 points, which answers 2
        // units. Expected: the item keeps 40 points, and there is no refusal. Why: restoring by units would move a
        // hand-set width to the nearest grid width, which the user did not ask for.
        let start = try Self.session([EditFixtures.button("hand", width: 40)], width: 1000)
        let preview = try Self.preview(5, on: start, "hand")
        let hand = try Self.item("hand", in: preview.draft)
        #expect(hand.explicitWidth == .fixed(40))
        #expect(preview.refusal == nil)
    }

    @Test("a drag to the right writes the width of the units it answers")
    func dragRightWritesTheAnsweredWidth() throws {
        // Input: an Auto button (3 units, 60 points) dragged 22 points right, which is one unit. Expected: 4 units,
        // which is 82 points, written as an explicit width, with no refusal. Why: one unit is 22 points, one step of
        // the grid.
        let start = try Self.session([Self.autoButton("auto")], width: 1000)
        let preview = try Self.preview(22, on: start, "auto")
        let auto = try Self.item("auto", in: preview.draft)
        #expect(auto.explicitWidth == .fixed(82))
        #expect(preview.refusal == nil)
    }

    @Test("a drag to the left narrows the item by its own units")
    func dragLeftNarrowsByItsUnits() throws {
        // Input: a 60 point button (3 units) dragged 22 points left, which is one unit. Expected: 2 units, which is 38
        // points, with no refusal. Why: a drag to the left is a narrowing, and a narrowing is never refused.
        let start = try Self.session([EditFixtures.button("hand", width: 60)], width: 1000)
        let preview = try Self.preview(-22, on: start, "hand")
        let hand = try Self.item("hand", in: preview.draft)
        #expect(hand.explicitWidth == .fixed(38))
        #expect(preview.refusal == nil)
    }

    @Test("a drag past the widest width the bar has room for stops there and shows the bar-full refusal")
    func dragPastTheWidestFitStopsThere() throws {
        // Input: two 60 point buttons, a and b, on a 348 point bar, which has 40 points spare. Dragging a 22 points
        // right answers 4 units (82 points), which fits beside b. Dragging it 44 points answers 5 units (104 points),
        // which would hide b, so the bar cuts the drag at 4 units. Expected: the 44 point preview is the 22 point
        // preview, with the bar-full refusal. Why: a drag stops at the widest width that hides nothing, and says why.
        let items = [EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60)]
        let start = try Self.session(items, width: 348)
        let fits = try Self.preview(22, on: start, "a")
        let cut = try Self.preview(44, on: start, "a")
        #expect(fits.refusal == nil)
        #expect(cut.draft == fits.draft)
        #expect(cut.refusal == .barFull)
    }

    @Test("a drag on a full bar keeps the draft as it began and shows the bar-full refusal")
    func dragOnAFullBarKeepsTheStart() throws {
        // Input: four 60 point buttons on a 374 point bar, which holds exactly three of them, a, b and c. Dragging a
        // 22 points right asks for 4 units, which would hide c. Expected: the draft as it began, with the bar-full
        // refusal, and the draft is not dirty. Why: a drag the bar cannot take shows nothing new, and the item keeps
        // the width it had.
        let items = ["a", "b", "c", "d"].map { EditFixtures.button($0, width: 60) }
        let start = try Self.session(items, width: 374)
        let preview = try Self.preview(22, on: start, "a")
        #expect(preview.draft == start)
        #expect(preview.refusal == .barFull)
        #expect(preview.draft.isDirty == false)
    }

    @Test("narrowing is never refused, even on a bar that already hides items")
    func narrowingIsNeverRefused() throws {
        // Input: three 60 point buttons on a 300 point bar, which holds only a, since b and c are hidden. Dragging a
        // 22 points left narrows a to 2 units. Expected: a is 38 points with no refusal. Why: a narrower item hides
        // nothing, so the bar takes it even when it is already short of room.
        let items = ["a", "b", "c"].map { EditFixtures.button($0, width: 60) }
        let start = try Self.session(items, width: 300)
        let preview = try Self.preview(-22, on: start, "a")
        let narrow = try Self.item("a", in: preview.draft)
        #expect(narrow.explicitWidth == .fixed(38))
        #expect(preview.refusal == nil)
    }

    @Test("a drag past the top of the kind's range stops at the top, which is not a full bar")
    func theKindsTopIsNotAFullBar() throws {
        // Input: a button at 9 units (192 points) on a 1000 point bar, dragged 500 points right.
        // Expected: it stops at 10 units, the top of a button's range, which is 214 points, with no
        // refusal. Why: the kind's own range is what says no here, not the bar being full, so the
        // bar-full note must not show there.
        let start = try Self.session([EditFixtures.button("wide", width: 192)], width: 1000)
        let preview = try Self.preview(500, on: start, "wide")
        let wide = try Self.item("wide", in: preview.draft)
        #expect(wide.explicitWidth == .fixed(214))
        #expect(preview.refusal == nil)
    }

    @Test("a movement that is not a number shows the draft as it began")
    func aMovementThatIsNotANumberShowsTheStart() throws {
        // Input: an Auto button dragged by NaN points. Expected: the draft as it began, with no refusal. Why: a pointer
        // value that is not a number is no movement, and it must neither trap nor change the item.
        let start = try Self.session([Self.autoButton("auto")], width: 1000)
        let preview = try Self.preview(.nan, on: start, "auto")
        #expect(preview.draft == start)
        #expect(preview.refusal == nil)
    }

    @Test("an infinite movement stops at the end of the kind's range without trapping")
    func anInfiniteMovementStopsAtTheRange() throws {
        // Input: a 60 point button (3 units) on a 1000 point bar, dragged to positive and to negative infinity.
        // Expected: 10 units (214 points) and 2 units (38 points), with no refusal. Why: the answer is cut into the
        // kind's range before it becomes an Int, so an extreme pointer value never traps.
        let start = try Self.session([EditFixtures.button("hand", width: 60)], width: 1000)
        let upward = try Self.preview(.infinity, on: start, "hand")
        let downward = try Self.preview(-.infinity, on: start, "hand")
        let high = try Self.item("hand", in: upward.draft)
        let low = try Self.item("hand", in: downward.draft)
        #expect(high.explicitWidth == .fixed(214))
        #expect(low.explicitWidth == .fixed(38))
        #expect(upward.refusal == nil)
        #expect(downward.refusal == nil)
    }

    @Test("a slider keeps its minimum when it widens")
    func aSliderKeepsItsMinimum() throws {
        // Input: a slider with a 60 point minimum and a 126 point preferred width (6 units), dragged 22 points right on
        // a 1000 point bar. Expected: 7 units, which is 148 points preferred, with the 60 point minimum kept. Why: a
        // slider's minimum is a setting of its own, and a resize must not raise it to the new width.
        let slider = BarItem(
            id: "vol", kind: .slider(.outputVolume), width: .flexible(minimum: 60, preferred: 126))
        let start = try Self.session([slider], width: 1000)
        let preview = try Self.preview(22, on: start, "vol")
        let volume = try Self.item("vol", in: preview.draft)
        #expect(volume.explicitWidth == .flexible(minimum: 60, preferred: 148))
    }

    @Test("a spacer takes units from 1 to 12")
    func aSpacerTakesItsOwnRange() throws {
        // Input: an Auto spacer, which is 1 unit (16 points), on a 1000 point bar, dragged 100 points left and then
        // 500 points right. Expected: left stays at 1 unit, the start, so the spacer is Auto again; right stops at
        // 12 units, which is 258 points, with no refusal. Why: the spacer's range is 1 to 12 units.
        let start = try Self.session([EditFixtures.spacer("gap")], width: 1000)
        let left = try Self.preview(-100, on: start, "gap")
        let right = try Self.preview(500, on: start, "gap")
        let gap = try Self.item("gap", in: right.draft)
        #expect(left.draft == start)
        #expect(gap.explicitWidth == .fixed(258))
        #expect(right.refusal == nil)
    }

    @Test("a start wider than its kind's range does not widen past its start on a drag to the right")
    func aStartAboveItsRangeKeepsItsSide() throws {
        // Input: a 300 point button, which is 14 units and above the 2 to 10 range, on a 1000 point bar, dragged 22
        // points right. Expected: the draft as it began, with no refusal, so a drag to the right never widens the item
        // past its own start. Why: the drag window is the range widened to take in the start, so its top is the start.
        // The drag to the left is not pinned here: the width writer clamps an answer above the kind's range down to
        // the range's top (WidthUnits.width(for:units:current:)), which is an open question for the controller.
        let start = try Self.session([EditFixtures.button("hand", width: 300)], width: 1000)
        let right = try Self.preview(22, on: start, "hand")
        #expect(right.draft == start)
        #expect(right.refusal == nil)
    }

    @Test("an id that names no item of the shown group has no preview")
    func anIDThatIsNotAnItemHasNoPreview() throws {
        // Input: a session on the function-key group, and the ids "zzz", "group-switch" and "pin", none of which is an
        // item of it, and the first item of the media-keys group, which the bar does not show now. Expected: no preview
        // for any of them. Why: the switch and the pin are not items, and an item of another group is not on the bar
        // being edited.
        let start = try Self.session([Self.autoButton("auto")], width: 1000)
        let other = try #require(PrebuiltGroups.mediaKeys.items.first).id
        for id in ["zzz", "group-switch", "pin", other] {
            #expect(ResizePreview.after(movedBy: 22, from: start, id: id) == nil, "the id '\(id)'")
        }
    }

    @Test("a preview changes only the item of the shown group and keeps its id, kind, title and symbol")
    func aPreviewChangesOnlyThatItem() throws {
        // Input: a titled button with a symbol and a 60 point width on the function-key group, dragged 22 points right.
        // Expected: the item keeps its id, kind, title and symbol, and the media-keys group and the unused list are as
        // they were. Why: a resize writes one width of one item and nothing else.
        let titled = BarItem(
            id: "mute", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Mute",
            symbol: "speaker.slash", width: .fixed(60))
        let start = try Self.session([titled], width: 1000)
        let preview = try Self.preview(22, on: start, "mute")
        let resized = try Self.item("mute", in: preview.draft)
        let media = PrebuiltGroups.mediaKeys.id
        #expect(resized.id == "mute")
        #expect(resized.kind == titled.kind)
        #expect(resized.title == "Mute")
        #expect(resized.symbol == "speaker.slash")
        #expect(preview.draft.resultingConfig.items(for: media) == start.resultingConfig.items(for: media))
        #expect(preview.draft.resultingConfig.unused == start.resultingConfig.unused)
    }

    @Test(
        "a drag that narrows and comes back is answered from the draft as it began, not from the narrow draft"
    )
    func aNarrowThenBackDragIsAnsweredFromTheStart() throws {
        // Input: a 60 point button a, a 60 point b and a 38 point d, on a 340 point bar, which holds a and b but not d.
        // A drag 22 points left narrows a to 2 units, 38 points, and that reveals d. The same press then comes back 22
        // points right. Expected: the narrow preview draws d with no refusal, and the way back widens a to 4 units,
        // 82 points, with no refusal, since beside b that fits and d stays hidden. Why: answered from the narrow
        // draft, the way back would hide d and stick at the narrow width; answered from the draft as it began, it
        // widens again.
        let items = [
            EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60),
            EditFixtures.button("d", width: 38)
        ]
        let start = try Self.session(items, width: 340)
        let narrow = try Self.preview(-22, on: start, "a")
        let back = try Self.preview(22, on: start, "a")
        let widened = try Self.item("a", in: back.draft)
        #expect(start.droppedCount == 1)
        #expect(narrow.refusal == nil)
        #expect(narrow.draft.droppedCount == 0)
        #expect(widened.explicitWidth == .fixed(82))
        #expect(back.refusal == nil)
    }
}
