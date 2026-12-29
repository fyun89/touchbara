import Testing

@testable import TouchbaraCore

/// The copy of an app tab stays the last group of the draft: a group added or restored goes before it,
/// a group moved to the end lands before it, and a move of the copy leaves it last.
@Suite("An app tab's copy stays the last group while groups are added, restored and moved")
struct EditSessionAppTabOrderTests {
    // Input: Chrome's app tab over two plain groups, the copy unchanged, and Add Group. Expected: the new group
    // sits before the copy, the copy is still the last group, and the session shows the new group. Why: the copy
    // is the last tab of the bar, so a group added after it would move it off the end.
    @Test("a group added while the copy is shown goes before the copy, which stays last")
    func addedGroupGoesBeforeTheCopy() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        guard case .added(let addedID) = session.addGroup() else {
            Issue.record("Add Group was refused on a list of two groups")
            return
        }
        let expected = ["group-1", "group-2", addedID.rawValue, copyID.rawValue]
        #expect(session.resultingConfig.groups.map(\.id.rawValue) == expected)
        #expect(session.layer == addedID)
    }

    // Input: Chrome's app tab over two plain groups, the copy's icon changed so that the copy is saved, and Add
    // Group. Expected: the saved document holds the new group and then the copy, last. Why: a saved copy keeps
    // its place as the last group of the file, as it keeps it in the draft.
    @Test("a changed copy stays the last group of the saved document after a group is added")
    func savedCopyStaysLastAfterAdd() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        #expect(session.setSymbol("xmark.circle", of: copyID) == .applied)
        guard case .added(let addedID) = session.addGroup() else {
            Issue.record("Add Group was refused on a list of two groups")
            return
        }
        let expected = ["group-1", "group-2", addedID.rawValue, copyID.rawValue]
        #expect(session.documentToSave.groups.map(\.id.rawValue) == expected)
    }

    // Input: Chrome's app tab over two plain groups, the copy unchanged, and the function-keys group restored
    // from the prebuilt groups. Expected: the restored group goes before the copy, which stays last, and the
    // session shows the restored group. Why: a restore puts a group back where a new group goes, so the copy
    // stays last here too.
    @Test("a restored group goes before the copy, which stays last")
    func restoredGroupGoesBeforeTheCopy() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        let restoredID = PrebuiltGroups.functionKeys.id
        #expect(session.restoreGroup(restoredID) == .applied)
        let expected = ["group-1", "group-2", restoredID.rawValue, copyID.rawValue]
        #expect(session.resultingConfig.groups.map(\.id.rawValue) == expected)
        #expect(session.layer == restoredID)
    }

    // Input: Chrome's app tab over three plain groups, the copy unchanged, and "Group 1" moved to the last place
    // of the whole list. Expected: "Group 1" lands before the copy, the copy is still the last group, and
    // the other groups keep their order. Why: a drop at the far end of the bar must not put a group after the
    // copy.
    @Test("a group moved to the last place lands before the copy, which stays last")
    func movedGroupLandsBeforeTheCopy() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 3)
        let copyID = try #require(session.appTabID)
        let first = try EditAppTabFixtures.groupID("group-1")
        #expect(session.moveGroup(first, to: 3) == .applied)
        let expected = ["group-2", "group-3", "group-1", copyID.rawValue]
        #expect(session.resultingConfig.groups.map(\.id.rawValue) == expected)
    }

    // Input: Chrome's app tab over two plain groups, the copy unchanged, and the copy moved to the first place.
    // Expected: the move is applied, the copy is still the last group, and the other groups keep their order.
    // Why: the copy has one place on the bar, the last, so a move of the copy changes nothing.
    @Test("a move of the copy to the first place leaves it last")
    func movedCopyStaysLast() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        #expect(session.moveGroup(copyID, to: 0) == .applied)
        let expected = ["group-1", "group-2", copyID.rawValue]
        #expect(session.resultingConfig.groups.map(\.id.rawValue) == expected)
    }
}
