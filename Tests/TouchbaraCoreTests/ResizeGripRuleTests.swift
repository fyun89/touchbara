import Testing

@testable import TouchbaraCore

/// A Split Right button stored under `id`, with the kind of its preset. Its preset id is
/// "app.herdr.split-right", so a copy stored under another id still resolves to that preset id.
/// A nil width is Auto.
private func splitRight(id: String = "app.herdr.split-right", width: ItemWidth? = nil) -> BarItem {
    BarItem(id: id, kind: .button(.appCommand(button: "app.herdr.split-right")), width: width)
}

@Suite("The resize grip: shown only on the one draft item that its bar item id names")
struct ResizeGripRuleTests {
    @Test("a single copy of an app command stored under its preset id shows the grip")
    func singlePresetIDCopyShowsGrip() {
        // Input: one Split Right stored under its preset id, with that id as the id of its bar item.
        // Expected: the grip shows. Why: the one copy is the item that a resize of that id writes.
        #expect(ResizeGripRule.showsGrip(barItemID: "app.herdr.split-right", in: [splitRight()]))
    }

    @Test("a single copy of an app command shows the grip beside other items of the draft")
    func copyBesideOtherItemsShowsGrip() {
        // Input: one Split Right under its preset id, a keystroke button and a spacer, with the preset id
        // as the bar item id. Expected: the grip shows. Why: only items that resolve to the id are counted.
        let items = [splitRight(), EditFixtures.button("key.a", width: 60), EditFixtures.spacer("spacer.1")]
        #expect(ResizeGripRule.showsGrip(barItemID: "app.herdr.split-right", in: items))
    }

    @Test("a lone copy of an app command stored under another id shows no grip")
    func loneCopyUnderAnotherIDShowsNoGrip() {
        // Input: one Split Right stored as "app.herdr.split-right-2", with no copy under the preset id, and
        // the preset id as the bar item id. Expected: no grip. Why: a resize of that id finds no item.
        let items = [splitRight(id: "app.herdr.split-right-2")]
        #expect(!ResizeGripRule.showsGrip(barItemID: "app.herdr.split-right", in: items))
    }

    @Test("two copies of one app command show no grip under their preset id")
    func twoCopiesShowNoGripUnderPresetID() {
        // Input: Split Right under its preset id, and a second copy stored as "app.herdr.split-right-2" at
        // 120 points, with the preset id as the bar item id. Expected: no grip. Why: both copies resolve to
        // that id, and a resize of it writes the first copy, so neither copy may show a grip.
        let items = [splitRight(), splitRight(id: "app.herdr.split-right-2", width: .fixed(120))]
        #expect(!ResizeGripRule.showsGrip(barItemID: "app.herdr.split-right", in: items))
    }

    @Test("a copy drawn under its own stored id shows no grip while another copy is in the draft")
    func copyDrawnUnderItsStoredIDShowsNoGrip() {
        // Input: the same two copies, with the bar item id being the second copy's stored id.
        // Expected: no grip. Why: a copy is found by its preset id, so no item resolves to this id.
        let items = [splitRight(), splitRight(id: "app.herdr.split-right-2", width: .fixed(120))]
        #expect(!ResizeGripRule.showsGrip(barItemID: "app.herdr.split-right-2", in: items))
    }

    @Test("a keystroke button shows the grip under its own id")
    func keystrokeButtonShowsGrip() {
        // Input: one keystroke button under "key.a", with that id as the bar item id.
        // Expected: the grip shows. Why: a button that is not an app command resolves to itself, so its one copy
        // keeps its grip.
        let items = [EditFixtures.button("key.a", width: 100)]
        #expect(ResizeGripRule.showsGrip(barItemID: "key.a", in: items))
    }

    @Test("a spacer shows the grip under its own id")
    func spacerShowsGrip() {
        // Input: one spacer under "spacer.1", with that id as the bar item id. Expected: the grip shows.
        // Why: a spacer resolves to itself, as any item that is not an app command does.
        #expect(ResizeGripRule.showsGrip(barItemID: "spacer.1", in: [EditFixtures.spacer("spacer.1")]))
    }

    @Test("an id that no item of the draft holds shows no grip")
    func absentIDShowsNoGrip() {
        // Input: one spacer under "spacer.1", and the bar item id "missing". Expected: no grip.
        // Why: no item resolves to that id, so a resize of it would find nothing to write.
        #expect(!ResizeGripRule.showsGrip(barItemID: "missing", in: [EditFixtures.spacer("spacer.1")]))
    }

    @Test("two items of one id that is not an app command show no grip")
    func duplicateIDShowsNoGrip() {
        // Input: two spacers that both hold "spacer.1", with that id as the bar item id. Expected: no grip.
        // Why: a resize of the id writes the first of the two, so neither may show a grip.
        let items = [EditFixtures.spacer("spacer.1"), EditFixtures.spacer("spacer.1")]
        #expect(!ResizeGripRule.showsGrip(barItemID: "spacer.1", in: items))
    }

    @Test("an app command whose preset is not known shows the grip under its own id")
    func unknownPresetShowsGrip() {
        // Input: an app command button under "app.unknown.button", which no preset holds, with that id as
        // the bar item id. Expected: the grip shows. Why: the bar draws it under its own id, and a resize of
        // that id is applied.
        let unknown = BarItem(
            id: "app.unknown.button", kind: .button(.appCommand(button: "app.unknown.button")))
        #expect(ResizeGripRule.showsGrip(barItemID: "app.unknown.button", in: [unknown]))
    }
}
