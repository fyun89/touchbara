import Testing

@testable import TouchbaraCore

/// A signal save cannot be refused, so it must never write more groups than the file holds. A named copy
/// stays in that save only while the list has room for it, so the save writes the other tabs' changes and
/// no copy that takes the file past the limit.
@Suite("A signal save of an app tab keeps the file within the group limit")
struct EditSessionAppTabSignalLimitTests {
    // Input: sixteen plain groups, Chrome's app tab with its copy unchanged, a switch button on "Group 1" that names
    // the copy, and a button removed from "Group 2". Expected: the signal save holds the sixteen plain groups without
    // the copy, keeps the removal on "Group 2", and encodes. Why: the copy would make seventeen groups, which the
    // encoder refuses, and a refused signal save loses every other tab's change.
    @Test(
        "a named copy that no longer fits is left out of the signal save, which still writes the other changes"
    )
    func namedCopyThatDoesNotFitIsLeftOutOfSignalSave() throws {
        var session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        let copyID = try #require(session.appTabID)
        let group1 = try EditAppTabFixtures.groupID("group-1")
        let group2 = try EditAppTabFixtures.groupID("group-2")
        session.layer = group1
        #expect(session.insert(EditSessionAppTabReferenceTests.switchButton(to: copyID), at: 0) == .applied)
        session.layer = group2
        let removed = try EditAppTabFixtures.firstItemID(session)
        #expect(session.remove(removed) == .applied)

        let signal = session.documentForSignalSave
        #expect(signal.groups.count == GroupLimits.countRange.upperBound)
        #expect(signal.groups.contains { $0.id == copyID } == false)
        #expect(signal.groups.first { $0.id == group2 }?.items.count == 1)
        _ = try signal.encoded()
    }

    // Input: fifteen plain groups, Chrome's app tab with its copy unchanged, and a switch button on "Group 1" that
    // names the copy, so the copy is the sixteenth group. Expected: the signal save keeps the copy as the last group,
    // holds sixteen groups, and encodes. Why: a copy that fits is saved with the switch that names it, so only a
    // copy that would pass the limit is left out.
    @Test("a named copy that still fits the limit is kept by the signal save")
    func namedCopyThatFitsIsKeptBySignalSave() throws {
        var session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound - 1)
        let copyID = try #require(session.appTabID)
        session.layer = try EditAppTabFixtures.groupID("group-1")
        #expect(session.insert(EditSessionAppTabReferenceTests.switchButton(to: copyID), at: 0) == .applied)

        let signal = session.documentForSignalSave
        #expect(signal.groups.count == GroupLimits.countRange.upperBound)
        #expect(signal.groups.last?.id == copyID)
        _ = try signal.encoded()
    }
}
