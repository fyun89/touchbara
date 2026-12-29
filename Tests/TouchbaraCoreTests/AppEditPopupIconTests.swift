import Testing

@testable import TouchbaraCore

/// The icon the Edit Bar popup's app tab draws: the app tab shows the icon of its app,
/// found by the app's bundle id, and a copy's tab or a group keeps the symbol it has. The choice is made in Core
/// because the app target has no tests, so this suite checks the bundle id that the app target draws. Every
/// session is built from the presets and the edit fixtures, never from typed items.
@Suite("Edit Bar popup: the app tab draws its app's icon, and the other tabs keep their symbols")
struct AppEditPopupIconTests {
    /// A session on Chrome's copy, the only group of its config, named "Chrome" and shown on its own.
    private static func copySession() throws -> (session: EditSession, copy: GroupID) {
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        let fitted = AppCopy.fittedItems(of: try EditAppTabFixtures.chrome(), width: EditAppTabFixtures.width)
        let group = BarGroup(id: copy, name: "Chrome", items: fitted, app: EditAppTabFixtures.chromeBundleID)
        let config = ConfigDocument(barHeight: 40, groups: [group], unused: [])
        let session = try #require(
            EditSession(config: config, layer: copy, barWidth: EditAppTabFixtures.width))
        return (session, copy)
    }

    // Input: Chrome's app tab on screen, with its provisional copy shown. Expected: the app tab's id is keyed to
    // Chrome's bundle id, so the app tab draws Chrome's icon. Why: the copy's symbol is a globe, and the
    // app tab shows the app's own icon, so the tab needs the bundle id to draw it.
    @Test("the app tab names its app's bundle id as the icon it draws")
    func theAppTabDrawsItsAppsIcon() throws {
        let session = try EditAppTabFixtures.chromeTab()
        let tab = try #require(session.appTabID)
        let state = AppEditPopup.state(for: .appTab(try EditAppTabFixtures.chrome()), in: session)
        #expect(state.appIconBundleIDs == [tab: EditAppTabFixtures.chromeBundleID])
    }

    // Input: Chrome's app tab, with another group shown after it. Expected: the app tab still names Chrome's bundle id.
    // Why: the strip keeps the app tab beside the group on screen, so the app tab keeps its icon on every tab.
    @Test("the app tab keeps its icon whichever tab is shown")
    func theAppTabKeepsItsIconWhileAnotherTabIsShown() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let tab = try #require(session.appTabID)
        _ = session.show(try EditAppTabFixtures.groupID("group-1"))
        let state = AppEditPopup.state(for: .appTab(try EditAppTabFixtures.chrome()), in: session)
        #expect(state.appIconBundleIDs == [tab: EditAppTabFixtures.chromeBundleID])
    }

    // Input: a copy's tab on screen, the copy being Chrome's own group. Expected: no tab names an app icon. Why: a copy
    // keeps the symbol it was given, since it is a group of the file and no provisional app tab stands for it.
    @Test("a copy's tab keeps its symbol and names no app icon")
    func aCopysTabNamesNoAppIcon() throws {
        let (session, copy) = try Self.copySession()
        let state = AppEditPopup.state(for: .copyTab(copy), in: session)
        #expect(state.appIconBundleIDs.isEmpty)
    }

    // Input: a plain group on screen, with no app. Expected: no tab names an app icon. Why: a group has no app, so its
    // tab keeps the symbol of the group.
    @Test("a group's tab keeps its symbol and names no app icon")
    func aGroupsTabNamesNoAppIcon() throws {
        let group = try EditAppTabFixtures.groupID("group-1")
        let config = try EditAppTabFixtures.plainConfig(groups: 2)
        let session = try #require(
            EditSession(config: config, layer: group, barWidth: EditAppTabFixtures.width))
        let state = AppEditPopup.state(for: .group(group), in: session)
        #expect(state.appIconBundleIDs.isEmpty)
    }
}
