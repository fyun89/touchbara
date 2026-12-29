import Testing

@testable import TouchbaraCore

@Suite("Bar modes")
struct BarModeTests {
    @Test("the menu titles are the prebuilt group names, in the order the menu lists them")
    func menuTitles() {
        // Input: the prebuilt groups in menu order. Expected: Function Keys, then Media Keys. Why: the menu shows each
        // group by its name, in order. The App Touch Bar is not a group, so it has no title here.
        #expect(PrebuiltGroups.all.map(\.name) == ["Function Keys", "Media Keys"])
    }

    @Test("a group's switch label is the group's name")
    func switchLabels() {
        // Input: the two prebuilt groups. Expected: the switch to each is labelled with its name.
        // The bar draws the switch, so only the names are checked here.
        #expect(PrebuiltGroups.functionKeys.name == "Function Keys")
        #expect(PrebuiltGroups.mediaKeys.name == "Media Keys")
    }

    @Test("each group has its own item list, and an id the config does not hold has none")
    func itemsForEachLayer() throws {
        // Input: a config whose two groups hold one spacer each. Expected: each group id gives its own items, and an id
        // that is not in the config gives nil. Why: `items(for:)` is the one lookup of a group's items. The App Touch
        // Bar is not a group, so it has no items.
        let keys = [BarItem(id: "keys", kind: .spacer)]
        let media = [BarItem(id: "media", kind: .spacer)]
        let keyGroup = BarGroup(id: PrebuiltGroups.functionKeys.id, name: "Function Keys", items: keys)
        let mediaGroup = BarGroup(id: PrebuiltGroups.mediaKeys.id, name: "Media Keys", items: media)
        let config = ConfigDocument(groups: [keyGroup, mediaGroup])
        #expect(config.items(for: PrebuiltGroups.functionKeys.id) == keys)
        #expect(config.items(for: PrebuiltGroups.mediaKeys.id) == media)
        let missing = try #require(GroupID("touchbar"))
        #expect(config.items(for: missing) == nil)
    }
}
