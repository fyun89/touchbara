import Testing

@testable import TouchbaraCore

@Suite("The next group is the switch button's target, as GroupTarget finds it")
struct GroupModeNextTargetTests {
    /// The `a` group, named Alpha, with no items.
    static let alpha = BarGroup(id: GroupID("a")!, name: "Alpha", items: [])
    /// The `b` group, named Bravo, with no items.
    static let bravo = BarGroup(id: GroupID("b")!, name: "Bravo", items: [])
    /// The `c` group, named Charlie, with no items.
    static let charlie = BarGroup(id: GroupID("c")!, name: "Charlie", items: [])
    /// The three groups in order: a, b and c.
    static let groups = [alpha, bravo, charlie]

    /// Input: groups a, b and c, with b selected. Expected: the next group is c, and the switch button's target finds
    /// the group c itself. Why: the switch shows the group that the next-group rule names, so the two must agree.
    @Test("with b selected the switch goes to c, and the target finds c")
    func switchFromBGoesToC() throws {
        let state = GroupModeState(selected: Self.bravo.id)
        let next = try #require(state.nextGroup(in: Self.groups.map(\.id)))
        #expect(next == Self.charlie.id)
        #expect(GroupTarget.resolve(next, in: Self.groups) == .found(Self.charlie))
    }

    /// Input: groups a, b and c, with c selected. Expected: the next group is a, wrapping from the last group to the
    /// first, and the target finds a. Why: the switch wraps around the list of groups.
    @Test("with c selected the switch wraps to a, and the target finds a")
    func switchFromCWrapsToA() throws {
        let state = GroupModeState(selected: Self.charlie.id)
        let next = try #require(state.nextGroup(in: Self.groups.map(\.id)))
        #expect(next == Self.alpha.id)
        #expect(GroupTarget.resolve(next, in: Self.groups) == .found(Self.alpha))
    }

    /// Input: one group, a, selected. Expected: no next group, so the switch has no target to find. Why: with one group
    /// there is no switch to draw and nothing to switch to.
    @Test("with one group there is no next group and so no switch target")
    func oneGroupHasNoSwitchTarget() {
        let state = GroupModeState(selected: Self.alpha.id)
        #expect(state.nextGroup(in: [Self.alpha.id]) == nil)
    }
}
