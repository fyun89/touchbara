import Testing

@testable import TouchbaraCore

/// Taking the copy of an app tab away ends the tab. An unlocked copy is a group the user may remove, and an
/// unchanged copy was never saved, so no saved group goes with it.
@Suite("Removing an unlocked app tab's copy ends the tab")
struct EditSessionAppTabRemovalTests {
    // Input: Chrome's app tab over two plain groups, the copy unchanged and unlocked, and the copy removed. Expected:
    // the removal applies, the tab ends, and the save still holds the two plain groups. Why: an unchanged copy was
    // never saved, so removing it leaves the saved groups as they were.
    @Test("removing the unchanged copy applies, ends the tab, and leaves the saved groups as they were")
    func removingUnchangedCopyEndsTab() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        #expect(session.removeGroup(copyID) == .applied)
        #expect(session.appTabID == nil)
        #expect(session.isAppTabLocked == false)
        #expect(session.documentToSave.groups.map(\.id.rawValue) == ["group-1", "group-2"])
    }
}
