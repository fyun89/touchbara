import Testing

@testable import TouchbaraCore

/// An Edit session that shows an app's built-in view as a provisional group. The copy sits last in the
/// draft. A save leaves it out while it is unchanged, and pins it for its app once it has changed. Every copy
/// here is made from the real Chrome preset, at a bar wide enough that no edit is refused for a full bar.
@Suite("An Edit Bar app tab holds a provisional copy of an app's built-in view")
struct EditSessionAppTabTests {
    // Input: the two fixture groups and Chrome's built-in view, with no copy yet. Expected: three groups,
    // the copy last, named "Chrome" with Chrome's bundle id, shown on the bar and not locked. Why: the Edit
    // Bar opens on the copy the user is about to edit, so the copy is the tab that is selected.
    @Test("opening the app tab appends the copy last, named after the app, and shows it")
    func openingAppendsCopyLastAndShowsIt() throws {
        let session = try EditAppTabFixtures.chromeTab()
        let copy = try #require(session.resultingConfig.groups.last)
        #expect(session.resultingConfig.groups.count == 3)
        #expect(copy.name == "Chrome")
        #expect(copy.app == EditAppTabFixtures.chromeBundleID)
        #expect(session.appTabID == copy.id)
        #expect(session.layer == copy.id)
        #expect(session.isAppTabLocked == false)
    }

    // Input: a group already named "Chrome" with the id "chrome-notes". Expected: the copy is "Chrome 2"
    // with the id "chrome-2", and its id is not the app view's. Why: a copy takes the first free name, and
    // its id follows the name.
    @Test("the copy takes the next free name and id when a group is already named after the app")
    func copyTakesNextFreeNameAndID() throws {
        var config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        let notes = try EditAppTabFixtures.groupID("chrome-notes")
        config.groups.append(BarGroup(id: notes, name: "Chrome", items: []))
        let session = try EditAppTabFixtures.tab(over: config)
        let copy = try #require(session.resultingConfig.groups.last)
        let expectedID = try EditAppTabFixtures.groupID("chrome-2")
        #expect(copy.name == "Chrome 2")
        #expect(copy.id == expectedID)
        #expect(copy.id != GroupID.appView)
    }

    // Input: Chrome's app tab opened and left alone. Expected: the save is the config as it was, the draft
    // is not dirty, no pin is carried and nothing is refused. Why: Done with no change writes nothing and
    // pins nothing.
    @Test("an unchanged app tab writes nothing: the save is the config, not dirty, no pin, no refusal")
    func unchangedTabWritesNothing() throws {
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        let session = try EditAppTabFixtures.tab(over: config)
        #expect(session.documentToSave == config)
        #expect(session.isDirty == false)
        #expect(session.appPin == nil)
        #expect(session.saveRefusal == nil)
    }

    // Input: the first button of the copy moved to the second place, then moved back. Expected: the move
    // marks the tab changed and the draft dirty; the move back leaves the tab unchanged, and the save is
    // the config again. Why: a change that is undone is no change.
    @Test("a change and the same change back write nothing")
    func changeAndChangeBackWriteNothing() throws {
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        var session = try EditAppTabFixtures.tab(over: config)
        let id = try EditAppTabFixtures.firstItemID(session)
        #expect(session.move(id, to: 1) == .applied)
        #expect(session.isAppTabChanged)
        #expect(session.move(id, to: 0) == .applied)
        #expect(session.isAppTabChanged == false)
        #expect(session.documentToSave == config)
        #expect(session.isDirty == false)
    }

    // Input: the first button removed from the copy. Expected: the save holds the config's groups with the
    // copy last, the pin names the copy's id for Chrome, the draft is dirty and nothing is refused. Why: a
    // changed copy is saved as one group, pinned for its app.
    @Test("a change makes one group, pinned for the app and saved last")
    func changeMakesOnePinnedGroup() throws {
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        var session = try EditAppTabFixtures.tab(over: config)
        let id = try EditAppTabFixtures.firstItemID(session)
        #expect(session.remove(id) == .applied)
        let saved = session.documentToSave
        let copy = try #require(saved.groups.last)
        #expect(saved.groups.count == config.groups.count + 1)
        #expect(saved.groups.dropLast().map(\.id) == config.groups.map(\.id))
        let pin = ConfigOwner.AppPin(bundleID: EditAppTabFixtures.chromeBundleID, view: copy.id)
        #expect(session.appPin == pin)
        #expect(session.isDirty)
        #expect(session.saveRefusal == nil)
    }

    // Input: the first button of the copy resized to another width, then resized back. Expected: the resize
    // marks the tab changed and gives it a pin; the resize back leaves it unchanged. Why: a width change
    // alone is a change, and a change back is not.
    @Test("a width change alone marks the app tab changed, and a change back does not")
    func widthChangeAloneMarksTabChanged() throws {
        var session = try EditAppTabFixtures.chromeTab()
        let id = try EditAppTabFixtures.firstItemID(session)
        let current = try #require(session.widthUnits(of: id))
        let reachable = session.maxUnits(for: id) ?? current
        let other = reachable > current ? current + 1 : current - 1
        #expect(session.resize(id, units: other) == .applied)
        #expect(session.isAppTabChanged)
        #expect(session.appPin != nil)
        #expect(session.resize(id, units: current) == .applied)
        #expect(session.isAppTabChanged == false)
    }

    // Input: the copy left unchanged, and a button moved on the function-keys group. Expected: the save
    // holds the function-keys change and no copy, the pin is nil and the draft is dirty. Why: a change on
    // another tab saves that tab alone, and a copy that did not change is never made.
    @Test("a change on another tab alone saves that tab and no copy, and pins nothing")
    func otherTabChangeSavesNoCopy() throws {
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        var session = try EditAppTabFixtures.tab(over: config)
        #expect(session.show(PrebuiltGroups.functionKeys.id) == .applied)
        let id = try EditAppTabFixtures.firstItemID(session)
        #expect(session.move(id, to: 1) == .applied)
        let saved = session.documentToSave
        #expect(saved.groups.map(\.id) == config.groups.map(\.id))
        #expect(saved.groups.first?.items.map(\.id) == session.items.map(\.id))
        #expect(session.appPin == nil)
        #expect(session.isDirty)
    }
}
