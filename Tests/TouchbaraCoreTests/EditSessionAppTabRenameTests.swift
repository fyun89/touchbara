import Testing

@testable import TouchbaraCore

/// The name of an app tab's copy follows the user's rename while that name is free, and falls back to the name
/// the app gives when another group already holds it.
@Suite("An app tab's copy keeps the user's name over an outside group that takes its old name")
struct EditSessionAppTabRenameTests {
    // Input: Chrome's copy renamed "My Chrome", then an outside write that adds a group named "Chrome", the
    // copy's first name. Expected: the copy keeps "My Chrome" and its id, the tab stays changed, and the pin
    // names the copy. Why: a user's rename wins over an outside collision while the renamed name is still
    // unique.
    @Test("a user's rename of the copy wins over an outside group that takes the copy's old name")
    func renameWinsOverOutsideOldName() throws {
        var session = try EditAppTabFixtures.chromeTab()
        let copyID = try #require(session.appTabID)
        #expect(session.renameGroup(copyID, to: "My Chrome") == .applied)
        let outside = try Self.outsideDocument(addingGroupNamed: "Chrome")
        session.rebase(onto: EditAppTabFixtures.write(outside), entryData: EditAppTabFixtures.entry)
        let copy = try #require(session.resultingConfig.groups.last)
        #expect(copy.name == "My Chrome")
        #expect(copy.id == copyID)
        #expect(session.isAppTabChanged)
        let pin = ConfigOwner.AppPin(bundleID: EditAppTabFixtures.chromeBundleID, view: copyID)
        #expect(session.appPin == pin)
    }

    // Input: Chrome's copy renamed "My Chrome", then an outside write that adds a group named "My Chrome". Expected:
    // the renamed name is taken, so the copy takes the first free name its app gives, "Chrome", and the tab is
    // unchanged, since only its name had changed. Why: a name another group holds cannot be kept, so the copy falls
    // back to the name its app gives.
    @Test("a user's rename that an outside group takes falls back to the app's first free name")
    func takenRenameFallsBackToAppName() throws {
        var session = try EditAppTabFixtures.chromeTab()
        let copyID = try #require(session.appTabID)
        #expect(session.renameGroup(copyID, to: "My Chrome") == .applied)
        let outside = try Self.outsideDocument(addingGroupNamed: "My Chrome")
        session.rebase(onto: EditAppTabFixtures.write(outside), entryData: EditAppTabFixtures.entry)
        let copy = try #require(session.resultingConfig.groups.last)
        #expect(copy.name == "Chrome")
        #expect(session.isAppTabChanged == false)
        #expect(session.appPin == nil)
    }

    /// The outside document of these tests: the two prebuilt groups `EditAppTabFixtures.chromeTab()` holds, and one
    /// more group named `name`, with the id "chrome-outside".
    private static func outsideDocument(addingGroupNamed name: String) throws -> ConfigDocument {
        var document = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        let id = try EditAppTabFixtures.groupID("chrome-outside")
        document.groups.append(BarGroup(id: id, name: name, items: []))
        return document
    }
}
