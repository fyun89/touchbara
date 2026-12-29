import Testing

@testable import TouchbaraCore

/// A locked app tab refuses every edit of its own copy with the lock reason: its name, its icon, its place, its
/// removal and a builder button added to it. The other groups keep working.
@Suite("A locked app tab refuses its group edits and a button add with the lock reason")
struct EditSessionAppTabLockRefusalTests {
    // Input: sixteen plain groups, Chrome's app tab unchanged (so locked), and a rename, an icon, a move and a
    // removal tried on the copy. Expected: each is refused as appTabLocked, and the draft stays as it was. Why:
    // the lock refuses every edit of the copy, since an unchanged copy on a full list has no room to be saved.
    @Test("a locked copy refuses a rename, an icon, a move and a removal with the lock reason")
    func lockedCopyRefusesGroupEdits() throws {
        var session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        let copyID = try #require(session.appTabID)
        let before = session.resultingConfig
        #expect(session.isAppTabLocked)
        #expect(session.renameGroup(copyID, to: "Renamed") == .refused(.appTabLocked))
        #expect(session.setSymbol("xmark.circle", of: copyID) == .refused(.appTabLocked))
        #expect(session.moveGroup(copyID, to: 0) == .refused(.appTabLocked))
        #expect(session.removeGroup(copyID) == .refused(.appTabLocked))
        #expect(session.resultingConfig == before)
    }

    // Input: the same locked tab, and a rename and a move of "Group 1". Expected: both are applied, and the tab
    // stays locked. Why: only the copy is locked, so the other groups still work on a full list.
    @Test("the other groups of a locked tab still rename and move")
    func otherGroupsOfLockedTabStillEdit() throws {
        var session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        let first = try EditAppTabFixtures.groupID("group-1")
        #expect(session.renameGroup(first, to: "Renamed") == .applied)
        #expect(session.moveGroup(first, to: 2) == .applied)
        #expect(session.isAppTabLocked)
    }

    // Input: the same locked tab, and a builder button added to the copy. Expected: the add is refused as
    // appTabLocked, nothing is hidden, and the draft and the Hidden items stay as they were. Why: a refused add
    // must not take the hidden path, which would change the saved Hidden items.
    @Test("a builder button added to a locked copy is refused with the lock reason and changes nothing")
    func lockedAddButtonIsRefused() throws {
        var session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        let before = session.resultingConfig
        let added = EditFixtures.button("new")
        let outcome = session.addButton(added, after: nil, width: EditAppTabFixtures.measure)
        #expect(outcome == .refused(.appTabLocked))
        #expect(session.resultingConfig == before)
        #expect(session.resultingConfig.unused.isEmpty)
    }
}
