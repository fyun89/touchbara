import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The config the three-group tests share: the groups `a`, `b` and `c` in menu order, each holding the items
/// given to it, 40 points tall and with nothing unused. The ids and names pass the group rules: unique ids,
/// and names of 1 to 24 characters.
private func threeGroups(_ a: [BarItem], _ b: [BarItem], _ c: [BarItem]) -> ConfigDocument {
    let groups = [
        BarGroup(id: GroupID("a")!, name: "A", items: a),
        BarGroup(id: GroupID("b")!, name: "B", items: b),
        BarGroup(id: GroupID("c")!, name: "C", items: c)
    ]
    return ConfigDocument(barHeight: 40, groups: groups, unused: [])
}

/// The config the reset tests share: the groups `a` and `b` only, so no built-in group id is in it.
private func twoGroups(_ a: [BarItem], _ b: [BarItem]) -> ConfigDocument {
    let groups = [
        BarGroup(id: GroupID("a")!, name: "A", items: a),
        BarGroup(id: GroupID("b")!, name: "B", items: b)
    ]
    return ConfigDocument(barHeight: 40, groups: groups, unused: [])
}

/// The edit rules with three groups. The keep rule and the inventory gather the items of every group but
/// the shown one, so an item that is only on the third group counts as an item of another group.
@Suite("Edit rules with three groups")
struct EditSessionThreeGroupTests {
    /// The bar width the tests use. A config of three groups counts the implicit 148 point group switch,
    /// so the bar is wide and no edit is refused for width.
    static let barWidth: CGFloat = 1200

    /// Input: `a` holds "x" and "y", `b` holds "other" and `c` holds the identical "x", on a 1200 point
    /// bar; "x" is removed from `a`. Expected: the removal applies and unused stays empty. Why: an item
    /// that stays on another group is not kept, and the third group is another group. A rule that looked
    /// only at the first other group, `b`, would keep "x".
    @Test("an item removed from a that stays only on the third group is not kept")
    func itemOnlyOnTheThirdGroupIsNotKept() throws {
        let config = threeGroups(
            [EditFixtures.button("x"), EditFixtures.button("y")], [EditFixtures.button("other")],
            [EditFixtures.button("x")])
        var session = try EditFixtures.session(config, layer: GroupID("a")!, width: Self.barWidth)
        #expect(session.remove("x") == .applied)
        #expect(!session.items.contains { $0.id == "x" })
        #expect(session.resultingConfig.unused.isEmpty)
    }

    /// Input: `a` holds "x" and "y", `b` holds "other" and `c` holds "another", on a 1200 point bar; "x"
    /// is removed from `a`. Expected: the removal applies and unused holds exactly the 100 point "x". Why:
    /// no other group holds "x", so it is kept and can come back later.
    @Test("an item removed from a that no other group holds is kept")
    func itemOnNoOtherGroupIsKept() throws {
        let config = threeGroups(
            [EditFixtures.button("x"), EditFixtures.button("y")], [EditFixtures.button("other")],
            [EditFixtures.button("another")])
        var session = try EditFixtures.session(config, layer: GroupID("a")!, width: Self.barWidth)
        #expect(session.remove("x") == .applied)
        #expect(session.resultingConfig.unused == [EditFixtures.button("x")])
    }

    /// Input: `a` holds "x", `b` holds "bOnly" and `c` holds "cOnly", and `a` is shown on a 1200 point
    /// bar. Expected: the inventory offers both "bOnly" and "cOnly". Why: the items of every other group
    /// are offered, not only the first one. An inventory that looked only at `b` would leave "cOnly" out.
    @Test("the inventory of a offers an item that is only on the third group")
    func inventoryOffersAnItemOnlyOnTheThirdGroup() throws {
        let config = threeGroups(
            [EditFixtures.button("x")], [EditFixtures.button("bOnly")], [EditFixtures.button("cOnly")])
        let session = try EditFixtures.session(config, layer: GroupID("a")!, width: Self.barWidth)
        let ids = session.inventory.map(\.id)
        #expect(ids.contains("bOnly"))
        #expect(ids.contains("cOnly"))
    }

    /// Input: `a` holds "shared" and "x", `b` holds "bOnly" and `c` holds "shared" and "cOnly", and `a`
    /// is shown on a 1200 point bar. Expected: the inventory holds no item with the id "shared", and it
    /// holds "cOnly" and "bOnly". Why: an item that is the same as one on the shown group is not offered
    /// again, wherever on the other groups that copy sits. The ids are not built-in ids, so no built-in
    /// entry stands in for them.
    @Test("the inventory of a does not offer an item of the third group that a also holds")
    func inventoryLeavesOutTheThirdGroupsOwnCopy() throws {
        let shared = EditFixtures.button("shared")
        let config = threeGroups(
            [shared, EditFixtures.button("x")], [EditFixtures.button("bOnly")],
            [shared, EditFixtures.button("cOnly")])
        let session = try EditFixtures.session(config, layer: GroupID("a")!, width: Self.barWidth)
        let ids = session.inventory.map(\.id)
        #expect(!ids.contains("shared"))
        #expect(ids.contains("bOnly"))
        #expect(ids.contains("cOnly"))
    }

    /// Input: `a` holds "x", and `b` and `c` both hold the identical "twin"; `a` is shown on a 1200
    /// point bar. Expected: exactly one entry has the id "twin". Why: identical copies are one item in the
    /// popup, so two groups that hold the same item do not offer it twice.
    @Test("identical copies on the second and the third group are offered once")
    func identicalCopiesOnTwoGroupsAreOfferedOnce() throws {
        let twin = EditFixtures.button("twin")
        let config = threeGroups([EditFixtures.button("x")], [twin], [twin])
        let session = try EditFixtures.session(config, layer: GroupID("a")!, width: Self.barWidth)
        #expect(session.inventory.filter { $0.id == "twin" }.count == 1)
    }

    /// Input: a config of the two groups `a` and `b` on a 1200 point bar, and a reset of "media-keys",
    /// which the config does not hold. Expected: the reset is refused with unknownGroup, the draft stays
    /// clean and the config is unchanged. Why: a reset can only target a group of the config, so a
    /// built-in group id that the file does not hold is refused, and nothing reaches the draft.
    @Test("a reset of media-keys is refused when the config does not hold that group")
    func resetOfMediaKeysIsRefusedWhenTheConfigLacksIt() throws {
        let config = twoGroups([EditFixtures.button("x")], [EditFixtures.button("y")])
        var session = try EditFixtures.session(config, layer: GroupID("a")!, width: Self.barWidth)
        #expect(session.reset(GroupID("media-keys")!) == .refused(.unknownGroup))
        #expect(session.isDirty == false)
        #expect(session.resultingConfig == config)
    }

    /// Input: a config of the two groups `a` and `b` on a 1200 point bar, and a reset of "function-keys",
    /// which the config does not hold. Expected: the reset is refused with unknownGroup, and the draft is
    /// unchanged: neither isDirty nor resultingConfig moves. Why: only the groups of the config are the
    /// ones a reset may target, even when a prebuilt group of that id exists.
    @Test("a reset of function-keys is refused when the config does not hold that group")
    func resetOfFunctionKeysIsRefusedWhenTheConfigLacksIt() throws {
        let config = twoGroups([EditFixtures.button("x")], [EditFixtures.button("y")])
        var session = try EditFixtures.session(config, layer: GroupID("a")!, width: Self.barWidth)
        #expect(session.reset(GroupID("function-keys")!) == .refused(.unknownGroup))
        #expect(session.isDirty == false)
        #expect(session.resultingConfig == config)
    }
}
