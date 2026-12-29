import Testing

@testable import TouchbaraCore

/// What the group switch on the bar shows for the group it leads to.
@Suite("The look of the group switch")
struct GroupSwitchLookTests {
    /// A group with the longest name a config allows, and no items.
    static let tools = BarGroup(id: GroupID("tools")!, name: "Visual Studio Code Tools", items: [])

    /// Input: the prebuilt `PrebuiltGroups.mediaKeys`. Expected: title "Media Keys", tooltip "Switch to
    /// Media Keys", candidates `["music.note", "square.grid.2x2"]` and the same tooltip as accessible name.
    /// Why: the switch has to say where it goes, in words and as an accessible name, and show the group's
    /// own icon with the default behind.
    @Test("the media keys group gives its name, its tooltip and its two icon names")
    func prebuiltMediaKeysGiveNameTooltipAndIcons() {
        let look = GroupSwitchLook(target: PrebuiltGroups.mediaKeys)
        #expect(look.title == "Media Keys")
        #expect(look.tooltip == "Switch to Media Keys")
        #expect(look.symbolCandidates == ["music.note", "square.grid.2x2"])
        #expect(look.accessibilityLabel == look.tooltip)
    }

    /// Input: a group named "Visual Studio Code Tools", the longest name a config allows. Expected: the
    /// full 24 characters in the title and in the tooltip. Why: the cell cuts a long name itself;
    /// shortening it here would also cut the accessible name, and the tooltip would no longer name the
    /// group.
    @Test("a name of 24 characters is kept whole in the title and the tooltip")
    func longNameIsKeptWhole() {
        let look = GroupSwitchLook(target: Self.tools)
        #expect(look.title == "Visual Studio Code Tools")
        #expect(look.tooltip == "Switch to Visual Studio Code Tools")
        #expect(look.accessibilityLabel == "Switch to Visual Studio Code Tools")
    }

    /// Input: a group whose symbol is "". Expected: candidates `["square.grid.2x2"]` only. Why: a group
    /// with no icon of its own has one name to try, the default, and the switch must not show nothing at
    /// all.
    @Test("a group with no symbol gives only the default icon name")
    func emptySymbolGivesDefaultCandidateOnly() {
        let group = BarGroup(id: GroupID("plain")!, name: "Plain", symbol: "", items: [])
        #expect(GroupSwitchLook(target: group).symbolCandidates == [BarGroup.defaultSymbol])
    }

    /// Input: the look of the same group twice. Expected: equal values. Why: the look is data, so the app
    /// can compare what it built with what it builds again and redraw only when something changed.
    @Test("the same group gives the same look twice")
    func sameGroupGivesEqualLooks() {
        let first = GroupSwitchLook(target: PrebuiltGroups.functionKeys)
        let again = GroupSwitchLook(target: PrebuiltGroups.functionKeys)
        #expect(first == again)
    }
}
