import Testing

@testable import TouchbaraCore

/// What the Edit Bar popup shows about the app's copy: the tab on screen, the line under the tabs,
/// the lock that dims the tiles and turns Reset Group off, and the accessible name of the app tab. Every session here
/// is built from the presets and the edit fixtures, never from typed items.
@Suite("Edit Bar popup: the tab on screen, the line, the lock and the app tab's name")
struct AppEditPopupTests {
    /// A group that is Chrome's copy, named "Chrome", holding the buttons the preset fits at the test width except
    /// the last `count` of them, and shown on its own. The buttons left off are the ones the bar leaves out, and
    /// the spacers stay where the preset fits them.
    private static func ownCopy(dropping count: Int = 0) throws -> EditSession {
        let fitted = AppCopy.fittedItems(of: try EditAppTabFixtures.chrome(), width: EditAppTabFixtures.width)
        let left = Set(buttonIDs(fitted).suffix(count))
        let copyID = try EditAppTabFixtures.groupID("chrome-copy")
        let copy = BarGroup(
            id: copyID, name: "Chrome", items: fitted.filter { !left.contains($0.id) },
            app: EditAppTabFixtures.chromeBundleID)
        let config = ConfigDocument(barHeight: 40, groups: [copy], unused: [])
        return try #require(EditSession(config: config, layer: copyID, barWidth: EditAppTabFixtures.width))
    }

    /// The ids of the buttons among `items`, in order. A spacer is a gap of the bar and never a button a copy can
    /// leave off, so it is not listed.
    private static func buttonIDs(_ items: [BarItem]) -> [String] {
        items.filter { item in
            if case .spacer = item.kind { return false }
            return true
        }.map(\.id)
    }

    // Input: Chrome's app tab on screen, with its copy shown. Expected: the app tab entry. Why: the copy is the app
    // tab's own tab, so the tab on screen is still the app tab.
    @Test("the app tab's own copy on screen is the app tab")
    func theAppTabsCopyOnScreenIsTheAppTab() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let session = try EditAppTabFixtures.chromeTab()
        let copy = try #require(session.appTabID)
        #expect(AppEditPopup.shownEntry(for: .appTab(chrome), layer: copy, appTabID: copy) == .appTab(chrome))
    }

    // Input: Chrome's app tab open, with another group's tab shown. Expected: that group. Why: a group shows no line
    // and no lock, so the popup reads the tab on screen as a group.
    @Test("another tab shown beside the app tab is a group")
    func anotherTabBesideTheAppTabIsAGroup() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let session = try EditAppTabFixtures.plainTab(groups: 2)
        let copy = try #require(session.appTabID)
        let other = try EditAppTabFixtures.groupID("group-1")
        #expect(AppEditPopup.shownEntry(for: .appTab(chrome), layer: other, appTabID: copy) == .group(other))
    }

    // Input: an existing copy opened as its own group, with the copy shown. Expected: the copy tab entry. Why: an
    // existing copy is edited as its own group, and its tab reads as the copy's.
    @Test("an existing copy on screen is the copy tab")
    func anExistingCopyOnScreenIsTheCopyTab() throws {
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        #expect(AppEditPopup.shownEntry(for: .copyTab(copy), layer: copy, appTabID: nil) == .copyTab(copy))
    }

    // Input: an existing copy opened, with another tab shown. Expected: that group. Why: the copy's line and lock go
    // with the copy's own tab, not with the tabs beside it.
    @Test("another tab shown beside a copy tab is a group")
    func anotherTabBesideACopyTabIsAGroup() throws {
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        let other = try EditAppTabFixtures.groupID("group-1")
        #expect(AppEditPopup.shownEntry(for: .copyTab(copy), layer: other, appTabID: nil) == .group(other))
    }

    // Input: a group entry, with any layer. Expected: a group. Why: a group that Edit Bar opened stays a group, as it
    // does today.
    @Test("a group entry stays a group whatever its layer is")
    func aGroupEntryStaysAGroup() throws {
        let group = try EditAppTabFixtures.groupID("group-1")
        #expect(AppEditPopup.shownEntry(for: .group(group), layer: group, appTabID: nil) == .group(group))
    }

    // Input: Chrome's app tab holding every button the preset shows at the test width. Expected: the line is the new
    // copy line alone, naming the copy "Chrome". Why: with no button left off the bar, no leftover sentence follows.
    @Test("an app tab that holds every button shows only the new copy line")
    func anAppTabHoldingEveryButtonShowsOnlyTheNewCopyLine() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let session = try EditAppTabFixtures.chromeTab()
        #expect(AppCopy.leftovers(of: chrome, placed: session.items).isEmpty)
        let state = AppEditPopup.state(for: .appTab(chrome), in: session)
        #expect(state.line == "Saves as a new group, \"Chrome\", used while Chrome is in front.")
    }

    // Input: Chrome's app tab with three of its buttons removed from the copy. Expected: the new copy line, then the
    // sentence that counts three buttons. Why: the line says how many buttons the bar leaves out, which a swap can
    // bring back.
    @Test("buttons left off the copy are counted in the app tab line")
    func buttonsLeftOffTheCopyAreCountedInTheAppTabLine() throws {
        var session = try EditAppTabFixtures.chromeTab()
        for id in Self.buttonIDs(session.items).prefix(3) {
            _ = session.remove(id)
        }
        let state = AppEditPopup.state(for: .appTab(try EditAppTabFixtures.chrome()), in: session)
        #expect(
            state.line
                == "Saves as a new group, \"Chrome\", used while Chrome is in front. "
                + "3 buttons are not on the bar. Drag one onto a button to swap.")
    }

    // Input: Chrome's app tab over sixteen plain groups, so the list is full and the copy is locked. Expected: the
    // lock is on, and the line names the group limit and Chrome's buttons. Why: a locked app tab changes nothing, so
    // it says why and its tiles are dimmed.
    @Test("a locked app tab says all groups are in use and is locked")
    func aLockedAppTabSaysAllGroupsAreInUse() throws {
        let session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        let state = AppEditPopup.state(for: .appTab(try EditAppTabFixtures.chrome()), in: session)
        #expect(state.isLocked)
        #expect(
            state.line
                == "All \(GroupLimits.countRange.upperBound) groups are in use. "
                + "Delete a group in Settings to change Chrome's buttons.")
    }

    // Input: the same locked app tab, with another tab shown. Expected: the lock is off and there is no line. Why: the
    // lock is the app tab's own, so the other tabs keep their tiles at full strength.
    @Test("the lock is off while another tab is shown")
    func theLockIsOffWhileAnotherTabIsShown() throws {
        var session = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        _ = session.show(try EditAppTabFixtures.groupID("group-1"))
        let state = AppEditPopup.state(for: .appTab(try EditAppTabFixtures.chrome()), in: session)
        #expect(state.isLocked == false)
        #expect(state.line == nil)
    }

    // Input: Chrome's app tab open, with the copy shown and then another tab shown. Expected: the tab is named
    // "Chrome buttons" in both cases. Why: the app tab's accessible name is the app's buttons, the switch's name for
    // the view, whichever tab is on screen.
    @Test("the app tab is named Chrome buttons whichever tab is shown")
    func theAppTabIsNamedAfterItsButtons() throws {
        var session = try EditAppTabFixtures.plainTab(groups: 2)
        let copy = try #require(session.appTabID)
        let chrome = try EditAppTabFixtures.chrome()
        #expect(AppEditPopup.state(for: .appTab(chrome), in: session).tabNames == [copy: "Chrome buttons"])
        _ = session.show(try EditAppTabFixtures.groupID("group-1"))
        #expect(AppEditPopup.state(for: .appTab(chrome), in: session).tabNames == [copy: "Chrome buttons"])
    }

    // Input: an existing copy opened as its own group, holding every button. Expected: the line says the changes are
    // saved in the group, the lock is off, and no tab gets a new name. Why: the copy is a group of the file, so its
    // line says where edits go and it is never locked.
    @Test("an existing copy's line says its changes are saved in its own group")
    func anExistingCopysLineSaysItsOwnGroup() throws {
        let session = try Self.ownCopy()
        let state = AppEditPopup.state(for: .copyTab(session.layer), in: session)
        #expect(state.line == "Chrome's own group is open. Changes are saved there.")
        #expect(state.isLocked == false)
        #expect(state.tabNames.isEmpty)
    }

    // Input: an existing copy opened with two of its buttons left off. Expected: the line says the group is open and
    // then counts the two buttons. Why: the leftover sentence follows the copy's line too, so the user can bring the
    // buttons back.
    @Test("an existing copy's line counts the buttons left off it")
    func anExistingCopysLineCountsTheButtonsLeftOff() throws {
        let session = try Self.ownCopy(dropping: 2)
        let state = AppEditPopup.state(for: .copyTab(session.layer), in: session)
        #expect(
            state.line
                == "Chrome's own group is open. Changes are saved there. "
                + "2 buttons are not on the bar. Drag one onto a button to swap.")
    }

    // Input: a group opened by Edit Bar, with the group shown. Expected: no line, no lock and no tab name. Why: a
    // group is no copy of an app, so Edit Bar shows nothing about one.
    @Test("a group shows no line, no lock and no app tab name")
    func aGroupShowsNothingAboutAnApp() throws {
        let config = try EditAppTabFixtures.plainConfig(groups: 2)
        let group = try EditAppTabFixtures.groupID("group-1")
        let session = try #require(
            EditSession(config: config, layer: group, barWidth: EditAppTabFixtures.width))
        let state = AppEditPopup.state(for: .group(group), in: session)
        #expect(state.line == nil)
        #expect(state.isLocked == false)
        #expect(state.tabNames.isEmpty)
    }
}
