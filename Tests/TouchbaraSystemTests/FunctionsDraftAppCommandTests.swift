import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Showing an app button through the Functions tab draft. The button is a reference to the app command of its
/// preset, held under the preset's id, and it is never a keystroke: Save writes the reference and nothing is typed.
@Suite("Functions tab draft: showing an app button")
struct FunctionsDraftAppCommandTests {
    /// The split-right button of the Herdr preset, the id the Hidden list offers it under.
    private let splitRight = "app.herdr.split-right"

    /// Input: the default config in a temporary folder, widened to 1400 points, and the split-right button shown
    /// after the first item. Expected: the id "app.herdr.split-right", the draft is dirty, and the button follows the
    /// first item as an app command reference. Why: showing an app button is an edit of the draft like any Show, so
    /// Save writes it, and the item holds the reference the runtime runs rather than a keystroke.
    @Test("showing an app button makes the draft dirty and places its reference after the selected item")
    func showingMakesTheDraftDirty() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            let first = try #require(tab.draft.session?.items.first).id
            #expect(tab.draft.showAppCommand(id: splitRight, after: first) == splitRight)
            #expect(tab.draft.isDirty)
            let placed = try #require(tab.draft.session?.items.dropFirst().first)
            #expect(placed.id == splitRight)
            #expect(placed.kind == .button(.appCommand(button: splitRight)))
        }
    }

    /// Input: the split-right button shown at place 0, before the first item of the default config at 1400 points.
    /// Expected: the button is the first item of the shown group. Why: a drop at a place lands the button where the
    /// drop reports, and Show at a place uses the same placement.
    @Test("showing at a place puts the button at that place")
    func showingAtAPlacePutsItThere() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            #expect(tab.draft.showAppCommand(id: splitRight, at: 0) == splitRight)
            #expect(tab.draft.session?.items.first?.id == splitRight)
        }
    }

    /// Input: the id "app.herdr.no-such-button", which no preset holds, shown at the end. Expected: nil, the draft
    /// stays clean, and the tab carries a note. Why: an id that is no app button must land nowhere, and the refusal
    /// says so rather than failing silently.
    @Test("an id that no app button has is refused with a note and changes nothing")
    func unknownIDIsRefused() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            #expect(tab.draft.showAppCommand(id: "app.herdr.no-such-button", at: 0) == nil)
            #expect(tab.draft.isDirty == false)
            #expect(tab.draft.message != nil)
        }
    }

    /// Input: the id "app.herdr.approve", the Herdr Approve preset, which types text and is no row of the command
    /// table, shown at the start of the default config at 1400 points. Expected: nil, and the draft stays clean. Why:
    /// a reference is written only to a button the command table holds, so a typing button of an app's presets is
    /// never saved as an app command that the runtime cannot resolve.
    @Test("a preset button that is no command row of the table is refused")
    func presetButtonOutsideTheTableIsRefused() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            #expect(tab.draft.showAppCommand(id: "app.herdr.approve", at: 0) == nil)
            #expect(tab.draft.isDirty == false)
        }
    }

    /// Input: the split-right button shown after the first item, then shown again at the same place. Expected: the
    /// second show answers nil, the shown group holds one copy of the id, and the first copy stays where it was. Why:
    /// one app button is one item, and the Hidden list offers no button the draft already holds, so a second copy
    /// never comes from the list.
    @Test("showing a button the draft already holds is refused and leaves one copy")
    func showingTwiceLeavesOneCopy() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            let first = try #require(tab.draft.session?.items.first).id
            #expect(tab.draft.showAppCommand(id: splitRight, after: first) == splitRight)
            #expect(tab.draft.showAppCommand(id: splitRight, at: 0) == nil)
            let copies = tab.draft.session?.items.filter { $0.id == splitRight }.count
            #expect(copies == 1)
        }
    }

    /// Input: the default config at 1034 points, where the default row fills the bar, and the split-right button
    /// shown at the end. Expected: nil, the draft stays clean, and the message is the bar-full note. Why: a full bar
    /// refuses an app button with the bar-full note and changes nothing, as it does for an installed app.
    @Test("a full bar refuses the button with the bar-full note and changes nothing")
    func fullBarRefusesTheButton() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1034)
            #expect(tab.draft.showAppCommand(id: splitRight, at: 0) == nil)
            #expect(tab.draft.isDirty == false)
            #expect(tab.draft.message == EditRefusalNote.fullBar)
        }
    }

    /// Input: the split-right button shown after the first item, then hidden. Expected: the hide is taken, the button
    /// leaves the shown group, and the popup offers it again under the same id at the width it was placed with. Why:
    /// Hide returns the button to Hidden with its width kept, so the next Show places it at the same width.
    @Test("hiding a placed app button keeps its id and its width for the popup")
    func hidingKeepsTheIDAndWidth() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            let first = try #require(tab.draft.session?.items.first).id
            _ = tab.draft.showAppCommand(id: splitRight, after: first)
            let placed = try #require(tab.draft.session?.items.first { $0.id == splitRight })
            #expect(tab.draft.hide(splitRight))
            #expect(tab.draft.session?.items.contains { $0.id == splitRight } == false)
            let offered = try #require(tab.draft.session?.inventory.first { $0.id == splitRight })
            #expect(offered.width == placed.width)
        }
    }

    /// Input: the split-right button shown, and its Displayed row selected in the list model of the draft. Expected:
    /// Hide is enabled for that row. Why: a placed app button is an item of the shown group like any other, so its
    /// row offers Hide.
    @Test("the Displayed row of a placed app button can be hidden")
    func placedButtonRowCanBeHidden() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            _ = tab.draft.showAppCommand(id: splitRight, at: 0)
            let model = try #require(tab.draft.listModel)
            let row = try #require(model.displayed.firstIndex { $0.id == splitRight })
            let actions = FunctionsActions(
                model: model, displayedSelection: row, hiddenSelection: nil, isDirty: true, isReadOnly: false)
            #expect(actions.canHide)
        }
    }

    /// Input: the split-right button shown. Expected: the builder may not edit it, since its item is not editable,
    /// and Delete Button refuses it, so the button stays on the shown group. Why: an app button is a reference the
    /// builder does not change, so its Edit is disabled and its Delete is refused.
    @Test("a placed app button is neither builder-editable nor deletable")
    func placedButtonIsNotBuilderEditable() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            _ = tab.draft.showAppCommand(id: splitRight, at: 0)
            let placed = try #require(tab.draft.session?.items.first { $0.id == splitRight })
            #expect(ButtonEditability.isEditable(placed) == false)
            #expect(tab.draft.deleteButton(splitRight) == false)
            #expect(tab.draft.session?.items.contains { $0.id == splitRight } == true)
        }
    }
}
