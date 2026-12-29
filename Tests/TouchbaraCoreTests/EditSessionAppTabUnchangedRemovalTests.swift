import Testing

@testable import TouchbaraCore

/// Taking away an app tab's copy leaves the Hidden list alone when the user never changed the copy. An
/// unchanged copy holds the app's built-in view and nothing the user changed, so none of its buttons goes
/// to Hidden and the draft stays clean.
/// A changed copy is removed as any group is: its kept buttons go to Hidden.
@Suite("Removing an app tab's copy leaves Hidden alone unless the user changed the copy")
struct EditSessionAppTabUnchangedRemovalTests {
    // Input: Chrome's app tab over two plain groups, the copy unchanged, and the copy removed. Expected: the removal
    // applies, Hidden gains no button, the draft equals the document the session started with, and the session is not
    // dirty. Why: an unchanged copy was never saved, so its removal must not write Chrome's buttons to Hidden or mark
    // the draft dirty.
    @Test("removing the unchanged copy puts no button in Hidden and leaves the draft clean")
    func removingUnchangedCopyLeavesNoTrace() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        #expect(session.removeGroup(copyID) == .applied)
        #expect(session.resultingConfig.unused.isEmpty)
        #expect(session.documentToSave == session.original)
        #expect(session.isDirty == false)
    }

    // Input: Chrome's app tab over two plain groups, the copy changed by a move of its first button, and the copy
    // removed. Expected: the removal applies, the moved button goes to Hidden, and the session is dirty. Why: a changed
    // copy is the user's own change, so its removal is an ordinary removal whose kept buttons reach Hidden.
    @Test("removing a changed copy moves its kept buttons to Hidden, as any removed group does")
    func removingChangedCopyMovesItsButtonsToHidden() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copyID = try #require(session.appTabID)
        let moved = try EditAppTabFixtures.firstItemID(session)
        #expect(session.move(moved, to: 1) == .applied)
        #expect(session.removeGroup(copyID) == .applied)
        #expect(session.resultingConfig.unused.contains { $0.id == moved })
        #expect(session.isDirty)
    }
}
