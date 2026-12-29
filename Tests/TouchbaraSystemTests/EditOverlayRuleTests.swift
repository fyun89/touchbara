import Testing

@testable import TouchbaraSystem

/// Which marks and drags an edit overlay allows on a locked app tab. A locked tab's buttons show no X and do
/// not drag, and its tiles refuse drags. Each case is a plain yes or no, and each test names its input and
/// its expected answer.
@Suite("Which marks and drags an edit overlay allows on a locked tab")
struct EditOverlayRuleTests {
    /// Input: a removable bar button on a group that is not locked. Expected: its X is drawn. Why: an unlocked
    /// button keeps the X it has always had.
    @Test("a removable button shows its X when its group is not locked")
    func removableShowsItsMarkWhenUnlocked() {
        #expect(EditOverlayRule.showsRemoveMark(removable: true, locked: false))
    }

    /// Input: a removable bar button on a locked tab. Expected: no X is drawn, so a press in its corner removes
    /// nothing. Why: a locked tab refuses every removal, so an X it cannot honour must not be drawn.
    @Test("a removable button shows no X on a locked tab")
    func lockedHidesTheMark() {
        #expect(!EditOverlayRule.showsRemoveMark(removable: true, locked: true))
    }

    /// Input: a popup tile, which is never removable, on a group that is not locked. Expected: no X. Why: a tile is
    /// not a bar button, so it never shows the mark a bar button shows.
    @Test("a popup tile never shows an X")
    func aTileNeverShowsTheMark() {
        #expect(!EditOverlayRule.showsRemoveMark(removable: false, locked: false))
    }

    /// Input: a draggable item on a group that is not locked. Expected: a drag may start. Why: an unlocked item keeps
    /// the drag edit mode has always had.
    @Test("a draggable item may start a drag when its group is not locked")
    func draggableDragsWhenUnlocked() {
        #expect(EditOverlayRule.allowsDrag(draggable: true, locked: false))
    }

    /// Input: a draggable bar button or tile on a locked tab. Expected: no drag starts. Why: a locked tab's buttons do
    /// not drag and its tiles refuse drags.
    @Test("a bar button or tile on a locked tab starts no drag")
    func lockedStartsNoDrag() {
        #expect(!EditOverlayRule.allowsDrag(draggable: true, locked: true))
    }

    /// Input: an item that may not be dragged, on a group that is not locked. Expected: no drag. Why: the overlay asks
    /// both questions, so an unlocked group never grants a drag the overlay did not allow.
    @Test("an item that may not be dragged never drags")
    func notDraggableNeverDrags() {
        #expect(!EditOverlayRule.allowsDrag(draggable: false, locked: false))
    }
}
