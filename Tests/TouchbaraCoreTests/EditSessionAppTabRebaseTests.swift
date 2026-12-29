import Testing

@testable import TouchbaraCore

/// An app tab follows an outside write of the config file. The copy is re-appended last with its edits,
/// its name follows the group set, and a write that fills the list locks the tab or refuses the save.
@Suite("An app tab follows an outside write of the config file")
struct EditSessionAppTabRebaseTests {
    // Input: fifteen plain groups, the copy changed by a move, then an outside write that adds a sixteenth
    // group. Expected: the edit stays on the copy, the tab is not locked, the save is refused with too many
    // groups, and the session stays on the copy. Why: a changed tab on a full list is refused at Done, and
    // the session stays open.
    @Test("an outside write fills the list while the app tab is changed: the save is refused")
    func outsideFillWithChangedTabRefusesSave() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 15)
        let id = try EditAppTabFixtures.firstItemID(session)
        #expect(session.move(id, to: 1) == .applied)
        let edited = session.items
        let filled = try EditAppTabFixtures.plainConfig(groups: GroupLimits.countRange.upperBound)
        session.rebase(onto: EditAppTabFixtures.write(filled), entryData: EditAppTabFixtures.entry)
        let shown = session.layer
        #expect(session.isAppTabLocked == false)
        #expect(shown == session.appTabID)
        #expect(session.items == edited)
        #expect(session.saveRefusal == .tooManyGroups)
        #expect(session.documentToSave.groups.count == GroupLimits.countRange.upperBound + 1)
        #expect(session.isDirty)
    }

    // Input: fifteen plain groups and Chrome's app tab unchanged, then an outside write that adds a
    // sixteenth group. Expected: the tab locks and stays on screen, and the save holds the sixteen groups
    // with no copy. Why: an unchanged tab locks when the list fills from outside.
    @Test("an outside write fills the list while the app tab is unchanged: the tab locks")
    func outsideFillWithUnchangedTabLocks() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 15)
        let filled = try EditAppTabFixtures.plainConfig(groups: GroupLimits.countRange.upperBound)
        session.rebase(onto: EditAppTabFixtures.write(filled), entryData: EditAppTabFixtures.entry)
        #expect(session.isAppTabLocked)
        #expect(session.layer == session.appTabID)
        #expect(session.documentToSave.groups.count == GroupLimits.countRange.upperBound)
        #expect(session.saveRefusal == nil)
    }

    // Input: the fixture groups with the copy unchanged, then an outside write that renames the media-keys
    // group. Expected: the outside name is kept, the copy stays last, and the session's original is the
    // written document. Why: a rebase keeps an outside edit of groups when the user changed none.
    @Test("a rebase keeps an outside edit of groups when the user changed none")
    func rebaseKeepsOutsideEditWhenUserChangedNone() throws {
        var session = try EditAppTabFixtures.chromeTab()
        var outside = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        let media = try #require(outside.groups.last)
        outside.groups[1] = BarGroup(id: media.id, name: "Music", symbol: media.symbol, items: media.items)
        session.rebase(onto: EditAppTabFixtures.write(outside), entryData: EditAppTabFixtures.entry)
        #expect(session.resultingConfig.groups.first { $0.id == media.id }?.name == "Music")
        #expect(session.resultingConfig.groups.last?.id == session.appTabID)
        #expect(session.original == outside)
    }

    // Input: the media-keys group removed on the draft, then an outside write that renames the
    // function-keys group. Expected: the draft keeps its removal, and the outside name is not taken, since
    // the user changed the groups. Why: a rebase keeps the draft when the user changed the groups.
    @Test("a rebase keeps the draft's groups when the user changed them")
    func rebaseKeepsDraftGroupsWhenUserChangedThem() throws {
        var session = try EditAppTabFixtures.chromeTab()
        #expect(session.removeGroup(PrebuiltGroups.mediaKeys.id) == .applied)
        let copyID = try #require(session.appTabID)
        var outside = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        let functionKeys = try #require(outside.groups.first)
        let renamed = BarGroup(
            id: functionKeys.id, name: "Keys", symbol: functionKeys.symbol, items: functionKeys.items)
        outside.groups[0] = renamed
        session.rebase(onto: EditAppTabFixtures.write(outside), entryData: EditAppTabFixtures.entry)
        #expect(session.resultingConfig.groups.map(\.id) == [PrebuiltGroups.functionKeys.id, copyID])
        #expect(session.resultingConfig.groups.first?.name == functionKeys.name)
    }

    // Input: the copy changed by a move, then an outside write that renames the media-keys group. Expected:
    // the session still shows the copy with the moved button, and the tab stays changed. Why: an outside
    // write while the app tab is shown keeps the tab and its edits.
    @Test("an outside write while the app tab is shown keeps the tab and its edits")
    func outsideWriteKeepsShownTabAndEdits() throws {
        var session = try EditAppTabFixtures.chromeTab()
        let id = try EditAppTabFixtures.firstItemID(session)
        #expect(session.move(id, to: 1) == .applied)
        let edited = session.items
        var outside = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        let media = try #require(outside.groups.last)
        outside.groups[1] = BarGroup(id: media.id, name: "Music", symbol: media.symbol, items: media.items)
        session.rebase(onto: EditAppTabFixtures.write(outside), entryData: EditAppTabFixtures.entry)
        #expect(session.layer == session.appTabID)
        #expect(session.items == edited)
        #expect(session.isAppTabChanged)
    }

    // Input: the copy changed by a move, then an outside write that adds a group named "Chrome" with the id
    // "chrome-outside". Expected: the copy takes the name "Chrome 2" and the id "chrome-2", the tab
    // stays shown, and the pin names the new id. Why: the copy and its pin follow an outside group of the
    // same name.
    @Test("an outside group named like the copy gives the copy a new name and id, and the pin follows")
    func outsideGroupNamedLikeCopyRenamesCopy() throws {
        var session = try EditAppTabFixtures.chromeTab()
        let id = try EditAppTabFixtures.firstItemID(session)
        #expect(session.move(id, to: 1) == .applied)
        var outside = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        let outsideID = try EditAppTabFixtures.groupID("chrome-outside")
        outside.groups.append(BarGroup(id: outsideID, name: "Chrome", items: []))
        session.rebase(onto: EditAppTabFixtures.write(outside), entryData: EditAppTabFixtures.entry)
        let expectedID = try EditAppTabFixtures.groupID("chrome-2")
        let copy = try #require(session.resultingConfig.groups.last)
        #expect(copy.name == "Chrome 2")
        #expect(copy.id == expectedID)
        #expect(session.layer == expectedID)
        let pin = ConfigOwner.AppPin(bundleID: EditAppTabFixtures.chromeBundleID, view: expectedID)
        #expect(session.appPin == pin)
    }
}
