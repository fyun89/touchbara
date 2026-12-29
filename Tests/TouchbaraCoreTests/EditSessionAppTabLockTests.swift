import Testing

@testable import TouchbaraCore

/// A full list of groups locks an unchanged app tab. The tab's own edits are refused with a note, while the
/// other tabs keep working and the saved file keeps the limit.
@Suite("A full list locks an unchanged app tab, and only that tab's own edits are refused")
struct EditSessionAppTabLockTests {
    // Input: sixteen plain groups, which is the whole list, and Chrome's app tab unchanged. Expected: the
    // tab is locked, every edit of it is refused with the app tab locked note, Add Group is refused, and
    // the draft is left as it was. Why: an unchanged copy on a full list cannot be saved, so an edit of it
    // would have nowhere to go.
    @Test("a full list locks an unchanged app tab, and every edit of it is refused")
    func fullListLocksUnchangedTab() throws {
        var session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        let before = session.documentToSave
        let id = try EditAppTabFixtures.firstItemID(session)
        let shown = session.layer
        let measure = EditAppTabFixtures.measure
        #expect(session.isAppTabLocked)
        #expect(session.remove(id) == .refused(.appTabLocked))
        #expect(session.move(id, to: 1) == .refused(.appTabLocked))
        #expect(session.insert(EditFixtures.button("new"), at: 0) == .refused(.appTabLocked))
        #expect(session.resize(id, units: 2) == .refused(.appTabLocked))
        #expect(session.swap(id, with: EditFixtures.button("swap")) == .refused(.appTabLocked))
        let replacement = EditFixtures.button("r")
        #expect(session.replaceButton(id, with: replacement, width: measure) == .refused(.appTabLocked))
        #expect(session.deleteButton(id) == .refused(.appTabLocked))
        #expect(session.resetOrClear() == .refused(.appTabLocked))
        #expect(session.reset(shown) == .refused(.appTabLocked))
        #expect(session.addGroup() == .refused(.tooManyGroups))
        #expect(session.documentToSave == before)
        #expect(session.isDirty == false)
    }

    // Input: sixteen plain groups, Chrome's app tab unchanged, and a button moved on another group.
    // Expected: the tab stays locked, the save holds all sixteen groups with no copy, nothing is refused,
    // and the draft is dirty. Why: other tabs still work on a full list, and the saved file keeps the limit.
    @Test("on a full list other tabs still change and save, and the file keeps the limit")
    func fullListOtherTabsSaveWithinLimit() throws {
        var session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        let other = try EditAppTabFixtures.groupID("group-1")
        #expect(session.show(other) == .applied)
        let id = try EditAppTabFixtures.firstItemID(session)
        #expect(session.move(id, to: 1) == .applied)
        #expect(session.isAppTabLocked)
        let saved = session.documentToSave
        #expect(saved.groups.count == GroupLimits.countRange.upperBound)
        #expect(saved.groups.allSatisfy { $0.app == nil })
        #expect(session.saveRefusal == nil)
        #expect(session.isDirty)
    }

    // Input: sixteen plain groups, Chrome's app tab unchanged, and the user moves to another group.
    // Expected: the switch applies, and the tab is still locked on the draft. Why: leaving a locked tab is
    // not an edit, so the user can reach every other tab from it.
    @Test("leaving a locked app tab applies: the switch is no edit")
    func leavingLockedTabApplies() throws {
        var session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        let other = try EditAppTabFixtures.groupID("group-2")
        #expect(session.show(other) == .applied)
        #expect(session.layer == other)
        #expect(session.isAppTabLocked)
    }

    // Input: fifteen plain groups and Chrome's app tab unchanged, then the tab changed. Expected: Add Group
    // is allowed while the tab is unchanged, and refused once the changed tab counts toward the limit. Why:
    // an unchanged tab is not saved, so it takes no room, while a changed one is saved as a group.
    @Test("Add Group counts the app tab only once it is changed")
    func addGroupCountsTabOnlyWhenChanged() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 15)
        #expect(session.canAddGroup)
        let id = try EditAppTabFixtures.firstItemID(session)
        #expect(session.move(id, to: 1) == .applied)
        #expect(session.canAddGroup == false)
    }

    // Input: one plain group and Chrome's app tab unchanged, then Remove Group on the plain group.
    // Expected: the removal is refused as the last group, since an unchanged copy is not saved and the file
    // would hold no group. Why: a file keeps at least one group, and the copy does not count as one while
    // it is unchanged.
    @Test("the only saved group cannot be removed while the app tab is unchanged")
    func lastSavedGroupStaysWhileTabUnchanged() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 1)
        let only = try EditAppTabFixtures.groupID("group-1")
        #expect(session.removeGroup(only) == .refused(.lastGroup))
        #expect(session.canRemoveGroup == false)
    }
}
