import Testing

@testable import TouchbaraCore

@Suite("The prebuilt groups that ship with the app")
struct PrebuiltGroupsTests {
    /// Whether `item` is a switchGroup button.
    static func isSwitch(_ item: BarItem) -> Bool {
        if case .button(.switchGroup) = item.kind {
            return true
        }
        return false
    }

    /// Input: the prebuilt groups in menu order. Expected: their ids are `function-keys` and then `media-keys`. Why: a
    /// config names its groups by these ids, and a new config starts with them.
    @Test("the prebuilt groups are function-keys and media-keys, in that order")
    func prebuiltIDsAndOrder() {
        #expect(PrebuiltGroups.all.map(\.id.rawValue) == ["function-keys", "media-keys"])
    }

    /// Input: every item of both prebuilt groups. Expected: none is a switchGroup button. Why: the bar draws the group
    /// switch itself when there are two or more groups, so a stored switch would be a second one.
    @Test("no prebuilt group holds a switchGroup button")
    func noPrebuiltItemIsASwitch() {
        for group in PrebuiltGroups.all {
            #expect(group.items.contains(where: Self.isSwitch) == false, "\(group.id.rawValue)")
        }
    }

    /// Input: the ids `function-keys`, `media-keys` and `coding`. Expected: `group(_:)` returns each prebuilt group for
    /// its id, and nil for `coding`, which no prebuilt group has. Why: the edit session restores a group's built-in
    /// items through this lookup, and a group with no built-in version has nothing to restore.
    @Test("the lookup finds each prebuilt group by its id and returns nil for an id with no prebuilt group")
    func lookupFindsEachGroup() {
        #expect(PrebuiltGroups.group(GroupID("function-keys")!) == PrebuiltGroups.functionKeys)
        #expect(PrebuiltGroups.group(GroupID("media-keys")!) == PrebuiltGroups.mediaKeys)
        #expect(PrebuiltGroups.group(GroupID("coding")!) == nil)
    }

    /// Input: the defaults of a new config. Expected: their groups are exactly the prebuilt groups, with the same ids,
    /// names, icons and items. Why: a new config and a set-aside config both start with the prebuilt groups.
    @Test("the defaults hold exactly the prebuilt groups")
    func defaultsHoldThePrebuiltGroups() {
        #expect(ConfigDocument.defaults.groups == PrebuiltGroups.all)
    }
}
