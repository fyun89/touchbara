import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The Functions rows of the default config with the function-key group shown on a 1200 point bar:
/// Displayed holds the 13 default buttons and then the pinned group switch row, and Hidden holds
/// the three spacer entries and the eight media-keys items. The tests read the row indices they
/// select from it.
private func defaultsModel() throws -> FunctionsListModel {
    let session = try EditFixtures.session(
        ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1200)
    return FunctionsListModel(session: session)
}

/// The Functions rows of a config with the function-key group only. The bar draws the group switch
/// with two or more groups, so a config of one group gives a Displayed list with no pinned row, and
/// its last row is a real item. The tests use it to check the moves with no pinned row in the way.
private func singleGroupModel() throws -> FunctionsListModel {
    let config = ConfigDocument(barHeight: 40, groups: [PrebuiltGroups.functionKeys], unused: [])
    let session = try EditFixtures.session(config, layer: PrebuiltGroups.functionKeys.id, width: 1200)
    return FunctionsListModel(session: session)
}

/// Which controls of the Functions tab are enabled, read from the two lists, the row each list holds
/// selected and the state of the draft. A row command needs the row it acts on, so it needs a selected
/// row that is not the pinned group switch row; Reset is there for any draft at all; Save and Revert
/// follow the draft alone; and the "Selected item" row shows for a movable Displayed row only. A
/// read-only draft, which an active Edit Bar or an invalid file makes, offers none of them.
@Suite("Functions tab controls")
struct FunctionsActionsTests {
    /// Input: the default config on the function-key group, no row selected in either list, and a
    /// dirty draft. Expected: canReset is on, canSave and canRevert are on because the draft is dirty,
    /// and Hide, Show, both moves and the "Selected item" row are all off; the same call with
    /// isDirty false turns off Save and Revert only. Why: a row command needs the row it acts on, so no
    /// selection enables none of them, while Reset can always throw a draft away and Save follows the
    /// draft, not the selection.
    @Test("nothing selected leaves reset only, and save and revert follow the draft")
    func nothingSelected() throws {
        let model = try defaultsModel()
        let dirty = FunctionsActions(
            model: model, displayedSelection: nil, hiddenSelection: nil, isDirty: true, isReadOnly: false)
        #expect(dirty.canReset == true)
        #expect(dirty.canSave == true)
        #expect(dirty.canRevert == true)
        #expect(dirty.canHide == false)
        #expect(dirty.canShow == false)
        #expect(dirty.canMoveUp == false)
        #expect(dirty.canMoveDown == false)
        #expect(dirty.showsSelectedItemRow == false)
        let clean = FunctionsActions(
            model: model, displayedSelection: nil, hiddenSelection: nil, isDirty: false, isReadOnly: false)
        #expect(clean.canReset == true)
        #expect(clean.canSave == false)
        #expect(clean.canRevert == false)
    }

    /// Input: the default config with Displayed row 0, the "Esc" button, selected, and no Hidden row
    /// selected. Expected: Hide, Move down and the "Selected item" row are on, and Move up is off.
    /// Why: Hide takes a real item out of the bar, Move up needs a row above the selected one, which row 0
    /// has none of, and Move down needs the row after it, which is the second button here.
    @Test("the first Displayed row can hide and move down, but not up")
    func firstDisplayedRowSelected() throws {
        let model = try defaultsModel()
        #expect(model.displayed.first?.id == "esc")
        let actions = FunctionsActions(
            model: model, displayedSelection: 0, hiddenSelection: nil, isDirty: true, isReadOnly: false)
        #expect(actions.canHide == true)
        #expect(actions.canMoveDown == true)
        #expect(actions.canMoveUp == false)
        #expect(actions.showsSelectedItemRow == true)
        #expect(actions.canShow == false)
        #expect(actions.canReset == true)
    }

    /// Input: the default config with the last movable Displayed row, "F12" at index 12, selected,
    /// and the row after it is the pinned group switch row. Expected: Hide, Move up and the "Selected
    /// item" row are on, and Move down is off. Why: a row under the switch can only move up, since the
    /// switch is the last row and is not an item, so nothing may move onto it.
    @Test("the last movable Displayed row can move up but not down")
    func lastMovableDisplayedRowSelected() throws {
        let model = try defaultsModel()
        let index = model.displayed.count - 2
        #expect(model.displayed[index].isPinned == false)
        #expect(model.displayed[index + 1].isPinned == true)
        let actions = FunctionsActions(
            model: model, displayedSelection: index, hiddenSelection: nil, isDirty: true, isReadOnly: false)
        #expect(actions.canMoveUp == true)
        #expect(actions.canMoveDown == false)
        #expect(actions.canHide == true)
        #expect(actions.showsSelectedItemRow == true)
    }

    /// Input: the default config with the pinned group switch row selected, the row that stands last
    /// in Displayed. Expected: Hide, both moves, the "Selected item" row and Show are all off, and
    /// Reset is on. Why: the switch row is not an item, so it can neither leave the bar nor move, and
    /// the selection sits in Displayed, so Show has no Hidden row either.
    @Test("the pinned group switch row enables no row control")
    func pinnedRowSelected() throws {
        let model = try defaultsModel()
        let index = model.displayed.count - 1
        #expect(model.displayed[index].isPinned == true)
        let actions = FunctionsActions(
            model: model, displayedSelection: index, hiddenSelection: nil, isDirty: true, isReadOnly: false)
        #expect(actions.canHide == false)
        #expect(actions.canMoveUp == false)
        #expect(actions.canMoveDown == false)
        #expect(actions.showsSelectedItemRow == false)
        #expect(actions.canShow == false)
        #expect(actions.canReset == true)
    }

    /// Input: the default config with Hidden row 0, the 16 point "Spacer" entry, selected. Expected:
    /// Show is on, and Hide, both moves and the "Selected item" row are off. Why: every Hidden entry can
    /// be placed on the shown group, the spacer entries included, and the Displayed commands have no
    /// Displayed row to act on.
    @Test("a Hidden spacer row can be shown")
    func hiddenSpacerRowSelected() throws {
        let model = try defaultsModel()
        #expect(model.hidden.first?.detail == "Always")
        let actions = FunctionsActions(
            model: model, displayedSelection: nil, hiddenSelection: 0, isDirty: true, isReadOnly: false)
        #expect(actions.canShow == true)
        #expect(actions.canHide == false)
        #expect(actions.canMoveUp == false)
        #expect(actions.canMoveDown == false)
        #expect(actions.showsSelectedItemRow == false)
        #expect(actions.canReset == true)
    }

    /// Input: the default config with a Displayed index past the last Displayed row and a Hidden index
    /// past the last Hidden row. Expected: every flag is off and Reset is on. The same model with the
    /// Displayed index out of range and Hidden row 0 selected turns on Show only. Why: an index a list
    /// does not hold counts as no selection, and each list is checked on its own, so one stale index
    /// cannot enable a command of the other list.
    @Test("an index out of range counts as no selection")
    func outOfRangeIndexCountsAsNoSelection() throws {
        let model = try defaultsModel()
        let both = FunctionsActions(
            model: model, displayedSelection: model.displayed.count, hiddenSelection: model.hidden.count,
            isDirty: true, isReadOnly: false)
        #expect(both.canReset == true)
        #expect(both.canSave == true)
        #expect(both.canHide == false)
        #expect(both.canShow == false)
        #expect(both.canMoveUp == false)
        #expect(both.canMoveDown == false)
        #expect(both.showsSelectedItemRow == false)
        let onlyHidden = FunctionsActions(
            model: model, displayedSelection: model.displayed.count, hiddenSelection: 0,
            isDirty: true, isReadOnly: false)
        #expect(onlyHidden.canShow == true)
        #expect(onlyHidden.canHide == false)
        #expect(onlyHidden.showsSelectedItemRow == false)
    }

    /// Input: the default config with the index -1 in both lists. Expected: every flag is off and Reset
    /// is on. Why: -1 is no row of either list, so it counts as no selection, and the tab offers no
    /// command that a list lookup would have to refuse.
    @Test("a negative index counts as no selection")
    func negativeIndexCountsAsNoSelection() throws {
        let model = try defaultsModel()
        let actions = FunctionsActions(
            model: model, displayedSelection: -1, hiddenSelection: -1, isDirty: true, isReadOnly: false)
        #expect(actions.canReset == true)
        #expect(actions.canSave == true)
        #expect(actions.canHide == false)
        #expect(actions.canShow == false)
        #expect(actions.canMoveUp == false)
        #expect(actions.canMoveDown == false)
        #expect(actions.showsSelectedItemRow == false)
    }

    /// Input: the default config with a Displayed row and a Hidden row selected, a dirty draft, and
    /// isReadOnly true, as an active Edit Bar or an invalid file makes it. Expected: all eight flags are
    /// off, Reset and the draft commands included. Why: a read-only draft offers no edit at all, so the
    /// tab is off whatever the selections and the draft say.
    @Test("a read-only draft turns every flag off, reset included")
    func readOnlyTurnsEveryFlagOff() throws {
        let model = try defaultsModel()
        let actions = FunctionsActions(
            model: model, displayedSelection: 0, hiddenSelection: 0, isDirty: true, isReadOnly: true)
        #expect(actions.canHide == false)
        #expect(actions.canShow == false)
        #expect(actions.canMoveUp == false)
        #expect(actions.canMoveDown == false)
        #expect(actions.canReset == false)
        #expect(actions.canSave == false)
        #expect(actions.canRevert == false)
        #expect(actions.showsSelectedItemRow == false)
    }

    /// Input: the default config with Displayed row 0 selected and a draft that is not dirty. Expected:
    /// Save and Revert are off, while Reset, Hide and the "Selected item" row stay on. Why: Save and
    /// Revert follow the draft alone, so a draft that matches the file has nothing to save and nothing
    /// to throw away, and the row commands do not depend on the draft.
    @Test("an unchanged draft disables save and revert, and nothing else")
    func unchangedDraftDisablesSaveAndRevert() throws {
        let model = try defaultsModel()
        let actions = FunctionsActions(
            model: model, displayedSelection: 0, hiddenSelection: nil, isDirty: false, isReadOnly: false)
        #expect(actions.canSave == false)
        #expect(actions.canRevert == false)
        #expect(actions.canReset == true)
        #expect(actions.canHide == true)
        #expect(actions.showsSelectedItemRow == true)
    }

    /// Input: a config with the function-key group only, whose Displayed list ends with "F12" and holds
    /// no pinned row, with that last row selected. Expected: Hide and Move up are on, Move down is off
    /// because no row follows it, and the "Selected item" row is on. Why: the bar draws the group switch
    /// only with two or more groups, so the last row of a one-group config is a real item, which can
    /// always move up.
    @Test("with no pinned row the last Displayed row moves up but not down, and hides")
    func lastRowOfASingleGroupConfig() throws {
        let model = try singleGroupModel()
        let index = model.displayed.count - 1
        #expect(model.displayed.allSatisfy { $0.isPinned == false })
        let actions = FunctionsActions(
            model: model, displayedSelection: index, hiddenSelection: nil, isDirty: true, isReadOnly: false)
        #expect(actions.canMoveUp == true)
        #expect(actions.canMoveDown == false)
        #expect(actions.canHide == true)
        #expect(actions.showsSelectedItemRow == true)
    }
}
