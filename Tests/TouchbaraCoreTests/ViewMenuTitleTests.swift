import Testing

@testable import TouchbaraCore

private typealias Fixtures = AppGroupChoiceFixtures

/// The words a menu shows for each item: its title, then in brackets why the item may not be chosen, or else the app
/// its group is marked for. The title alone is what the existing menu tests read, so the words the menu adds are
/// tested here.
@Suite("Menus show the app a marked group belongs to, and the reason a greyed group may not be chosen")
struct ViewMenuTitleTests {
    /// Input: a copy named "Chrome 2" marked for Chrome, offered with no use. Expected: the title is "Chrome 2", the
    /// mark name is "Chrome", and the menu title is "Chrome 2 (Chrome)". Why: the Settings lists show which app a
    /// marked group belongs to, so Chrome's copy can be told from an ordinary group of the same look.
    @Test("a group marked for Chrome shows Chrome's short name beside its title")
    func markedGroupShowsTheAppName() throws {
        let copy = Fixtures.group("chrome-copy-2", name: "Chrome 2", app: Fixtures.chromeID)
        let item = try #require(ViewMenuItem.groups([copy]).first)
        #expect(item.title == "Chrome 2")
        #expect(item.markName == "Chrome")
        #expect(item.menuTitle == "Chrome 2 (Chrome)")
    }

    /// Input: an ordinary group named "Coding" that no app marks. Expected: no mark name, and the menu title is the
    /// title alone. Why: an ordinary group gets no words it does not need.
    @Test("an ordinary group shows its title alone")
    func ordinaryGroupShowsItsTitleAlone() throws {
        let item = try #require(ViewMenuItem.groups([Fixtures.group("coding", name: "Coding")]).first)
        #expect(item.markName == nil)
        #expect(item.menuTitle == "Coding")
    }

    /// Input: a group named "Coding" marked with the empty bundle id. Expected: no mark name, and the title alone.
    /// Why: an empty mark is no mark, the same rule the choice of groups for an app reads.
    @Test("an empty mark is no mark, so the title is shown alone")
    func emptyMarkIsNoMark() throws {
        let group = Fixtures.group("coding", name: "Coding", app: "")
        let item = try #require(ViewMenuItem.groups([group]).first)
        #expect(item.markName == nil)
        #expect(item.menuTitle == "Coding")
    }

    /// Input: a group named "Tool" marked for the bundle id "com.example.tool", which no preset belongs to.
    /// Expected: the mark name is the bundle id, and the menu title ends in it. Why: an app with no preset is named
    /// by its bundle id, the same name the reason of a greyed group uses.
    @Test("an app with no preset is named by its bundle id")
    func unknownAppIsNamedByItsBundleID() throws {
        let group = Fixtures.group("tool", name: "Tool", app: "com.example.tool")
        let item = try #require(ViewMenuItem.groups([group]).first)
        #expect(item.markName == "com.example.tool")
        #expect(item.menuTitle == "Tool (com.example.tool)")
    }

    /// Input: a copy of Chrome that holds one of Chrome's own buttons, offered to the Default Group, which the
    /// copy may not take. Expected: the item is greyed, and its menu title is "Chrome 2 (Used only with Chrome)".
    /// Why: a greyed item shows the reason it cannot be chosen in place of the app's name, so the user sees why.
    @Test("a greyed group shows its reason in place of the app's name")
    func greyedGroupShowsItsReason() throws {
        let button = try Fixtures.chromeButton()
        let copy = Fixtures.group("chrome-copy-2", name: "Chrome 2", items: [button], app: Fixtures.chromeID)
        let item = try #require(ViewMenuItem.groups([copy], use: .defaultGroup).first)
        #expect(item.isDisabled)
        #expect(item.menuTitle == "Chrome 2 (Used only with Chrome)")
    }

    /// Input: the copy of Chrome offered with its own mark as the normal view. Expected: the title carries
    /// " (normal)", and the app's name comes after it: "Chrome 2 (normal) (Chrome)". Why: the normal mark belongs
    /// to the title, and the app's name is added after it, so neither hides the other.
    @Test("the normal mark stays on the title, and the app's name comes after it")
    func normalMarkComesBeforeTheAppName() throws {
        let copy = Fixtures.group("chrome-copy-2", name: "Chrome 2", app: Fixtures.chromeID)
        let item = try #require(ViewMenuItem.groups([copy], normal: copy.id).first)
        #expect(item.title == "Chrome 2 (normal)")
        #expect(item.menuTitle == "Chrome 2 (normal) (Chrome)")
    }

    /// Input: the app's own buttons of Chrome's preset. Expected: no mark name, and the menu title is the title,
    /// "Chrome buttons". Why: the app's own buttons are not a group, so nothing is added beside them.
    @Test("the app's own buttons show their title alone")
    func appButtonsShowTheirTitleAlone() throws {
        let preset = try BarViewsFixtures.preset(Fixtures.chromeID)
        let item = ViewMenuItem.appButtons(of: preset, isNormal: false)
        #expect(item.markName == nil)
        #expect(item.menuTitle == "Chrome buttons")
    }
}
