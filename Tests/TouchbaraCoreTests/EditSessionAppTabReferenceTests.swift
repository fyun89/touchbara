import Testing

@testable import TouchbaraCore

/// A copy that a view, an app pin or a switch button names is saved and never dropped, so no reference to it
/// goes dangling. A copy that nothing names stays out of the save while it is unchanged.
@Suite("An unchanged app tab's copy is saved when a view, a pin or a switch button names it")
struct EditSessionAppTabReferenceTests {
    // Input: Chrome's app tab over two plain groups, the copy unchanged, and a switch button on "Group 1" that
    // names the copy. Expected: both saves hold the copy as the last group, the switch button still names it,
    // no pin is written, since the copy did not change, and the draft is dirty. Why: a copy the save dropped
    // would leave the switch button pointing at nothing.
    @Test("a switch button that names the unchanged copy keeps the copy in both saves")
    func switchButtonKeepsUnchangedCopy() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        session.layer = try EditAppTabFixtures.groupID("group-1")
        #expect(session.insert(Self.switchButton(to: copyID), at: 0) == .applied)
        #expect(session.documentToSave.groups.last?.id == copyID)
        #expect(session.documentForSignalSave.groups.last?.id == copyID)
        #expect(session.appPin == nil)
        #expect(session.isDirty)
    }

    // Input: Chrome's app tab over two plain groups, the copy unchanged, and the Default Group set to the copy.
    // Expected: the save holds the copy as the last group, and the main view still names it. Why: a main view
    // that named a copy the save dropped would silently fall back to the first group.
    @Test("a main view that names the unchanged copy keeps the copy in the save")
    func mainViewKeepsUnchangedCopy() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        session.resultingConfig.mainView = copyID
        #expect(session.documentToSave.mainView == copyID)
        #expect(session.documentToSave.groups.last?.id == copyID)
    }

    // Input: Chrome's app tab over two plain groups, the copy unchanged, and a pin of another app in the draft
    // that names the copy. Expected: the save holds the copy as the last group, and the pin still names it.
    // Why: a pin the save would drop with the copy is a view the user chose, so the copy stays.
    @Test("an app pin that names the unchanged copy keeps the copy in the save")
    func appPinKeepsUnchangedCopy() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        session.resultingConfig.appMainViews["com.example.other"] = copyID.rawValue
        #expect(session.documentToSave.appMainViews["com.example.other"] == copyID.rawValue)
        #expect(session.documentToSave.groups.last?.id == copyID)
    }

    // Input: Chrome's app tab over two plain groups, the copy unchanged, and nothing that names it. Expected: both
    // saves leave the copy out, so the file holds the two plain groups. Why: an unchanged copy that nothing names
    // is never written, so a file that never held an app tab keeps its groups as they were.
    @Test("an unchanged copy that nothing names is left out of both saves")
    func unnamedUnchangedCopyIsLeftOut() throws {
        let session = try EditAppTabFixtures.plainTab(groups: 2)
        #expect(session.documentToSave.groups.map(\.id.rawValue) == ["group-1", "group-2"])
        #expect(session.documentForSignalSave.groups.map(\.id.rawValue) == ["group-1", "group-2"])
    }

    // Input: sixteen plain groups, Chrome's app tab unchanged, and a switch button on "Group 1" that names the
    // copy. Expected: the save would hold seventeen groups, so `saveRefusal` is tooManyGroups, and the tab stays
    // locked as an unchanged copy on a full list is. Why: a copy a button names takes a place in the saved file,
    // so the sixteen group limit refuses the save, as it refuses a changed copy.
    @Test("a copy that a button names on a full list takes a place, so the save is refused")
    func namedCopyOnFullListRefusesSave() throws {
        var session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        let copyID = try #require(session.appTabID)
        session.layer = try EditAppTabFixtures.groupID("group-1")
        #expect(session.insert(Self.switchButton(to: copyID), at: 0) == .applied)
        #expect(session.isAppTabLocked)
        #expect(session.saveRefusal == .tooManyGroups)
    }

    // Input: Chrome's app tab over two plain groups, the copy unchanged, a switch button on "Group 1" that names the
    // copy, and then an outside write that adds an unrelated group. Expected: the copy keeps its id, and the switch
    // button on "Group 1" still names it. Why: the copy's own references do not block its id, so a write elsewhere
    // never breaks a button the user placed on the copy.
    @Test("a switch button placed on the copy still names it after an outside write adds another group")
    func switchOnCopyFollowsCopyThroughOutsideWrite() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        let group1 = try EditAppTabFixtures.groupID("group-1")
        session.layer = group1
        let switchItem = Self.switchButton(to: copyID)
        #expect(session.insert(switchItem, at: 0) == .applied)
        var outside = try EditAppTabFixtures.plainConfig(groups: 2)
        outside.groups.append(
            BarGroup(id: try EditAppTabFixtures.groupID("outside"), name: "Outside", items: []))
        session.rebase(onto: EditAppTabFixtures.write(outside), entryData: EditAppTabFixtures.entry)
        #expect(session.appTabID == copyID)
        let items = try #require(session.resultingConfig.items(for: group1))
        #expect(items.contains { $0 == switchItem })
    }

    /// A switch button, as the draft would hold it, that opens the group `target`.
    static func switchButton(to target: GroupID) -> BarItem {
        BarItem(
            id: "to-\(target.rawValue)", kind: .button(.switchGroup(target)), title: "Switch",
            width: .fixed(100))
    }
}
