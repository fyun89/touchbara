import Testing

@testable import TouchbaraCore

/// A group with the id parsed from `id` and the name `name`, holding no items: the shape the naming
/// rules read. A force unwrap is fine in a test, since every id given here is valid by construction.
private func group(_ id: String, _ name: String) -> BarGroup {
    BarGroup(id: GroupID(id)!, name: name, items: [])
}

/// The name a new group takes from a base, the text it starts from: the base itself while no group uses
/// it, else "<base> 2", "<base> 3" and so on, the first number left free. Names are compared the way
/// `GroupNaming` compares them today, trimmed of edge spaces and without case, so the series of one app
/// copy, "Chrome", "Chrome 2", "Chrome 3", is the series "New Group" has always taken on another base.
/// Each test gives its groups, its base and the one name the rule must answer, so every answer can be read
/// off by hand.
@Suite("A fresh group name from a base")
struct GroupNamingBaseTests {
    /// Input: no groups at all, and the base "Chrome". Expected: "Chrome". Why: the first name a base takes
    /// is the base itself, so an app copy is named after its app and no number is spent on the first of them.
    @Test("with no groups the fresh name is the base itself")
    func withNoGroupsTheFreshNameIsTheBaseItself() {
        #expect(GroupNaming.freshName(in: [], base: "Chrome") == "Chrome")
    }

    /// Input: one group named "Chrome", then two groups named "Chrome" and "Chrome 2", each with the base
    /// "Chrome". Expected: "Chrome 2" and then "Chrome 3". Why: a base another group already uses is taken,
    /// so the series moves to the first number no group uses, and two groups never carry one name.
    @Test("a base another group uses takes the first free number")
    func aBaseAnotherGroupUsesTakesTheFirstFreeNumber() {
        let one = [group("a", "Chrome")]
        #expect(GroupNaming.freshName(in: one, base: "Chrome") == "Chrome 2")
        let two = [group("a", "Chrome"), group("b", "Chrome 2")]
        #expect(GroupNaming.freshName(in: two, base: "Chrome") == "Chrome 3")
    }

    /// Input: one group named "  chrome ", the name in another case and padded with spaces at both edges,
    /// and the plain base "Chrome". Expected: "Chrome 2". Why: a name is compared trimmed and without case,
    /// the reading `ConfigDocument.nameKey` gives it, so another spelling of a taken name still blocks the
    /// base and a number is spent rather than two groups carrying one name.
    @Test("case and edge spaces do not free a base another group uses")
    func caseAndEdgeSpacesDoNotFreeABaseAnotherGroupUses() {
        let groups = [group("a", "  chrome ")]
        #expect(GroupNaming.freshName(in: groups, base: "Chrome") == "Chrome 2")
    }

    /// Input: groups named "Chrome" and "Chrome 3", with no group named "Chrome 2", and the base "Chrome".
    /// Expected: "Chrome 2". Why: the first number left free is filled, so a gap in the series is used
    /// rather than skipped and the numbers stay as close together as the names in the file allow.
    @Test("a number left free in the series is filled")
    func aNumberLeftFreeInTheSeriesIsFilled() {
        let groups = [group("a", "Chrome"), group("b", "Chrome 3")]
        #expect(GroupNaming.freshName(in: groups, base: "Chrome") == "Chrome 2")
    }

    /// Input: no groups, one group named "New Group", and groups named "New Group" and "New Group 2",
    /// each asked for with the base left out and with `GroupNaming.newGroupName` as the base. Expected: "New
    /// Group", "New Group 2" and "New Group 3", and the same name from both calls in each case. Why: the
    /// base defaults to the name a new group starts with, so the call made today keeps its answer and an
    /// ordinary new group is named exactly as it was before a base was ever offered.
    @Test("the base defaults to the name a new group starts with")
    func theBaseDefaultsToTheNameANewGroupStartsWith() {
        let empty: [BarGroup] = []
        let one = [group("a", "New Group")]
        let two = [group("a", "New Group"), group("b", "New Group 2")]
        #expect(GroupNaming.freshName(in: empty) == "New Group")
        #expect(GroupNaming.freshName(in: one) == "New Group 2")
        #expect(GroupNaming.freshName(in: two) == "New Group 3")
        #expect(GroupNaming.freshName(in: empty, base: GroupNaming.newGroupName) == "New Group")
        #expect(GroupNaming.freshName(in: one, base: GroupNaming.newGroupName) == "New Group 2")
        #expect(GroupNaming.freshName(in: two, base: GroupNaming.newGroupName) == "New Group 3")
        for groups in [empty, one, two] {
            let plain = GroupNaming.freshName(in: groups)
            let withBase = GroupNaming.freshName(in: groups, base: GroupNaming.newGroupName)
            #expect(plain == withBase)
        }
    }

    /// Input: groups named "New Group" and "New Group 2" with the base "Chrome", and one group named
    /// "Chrome" with the base left out. Expected: "Chrome", and then "New Group". Why: each base keeps its
    /// own series, so an app copy is never pushed off its own name by an ordinary group, and a new group is
    /// never pushed off by a copy.
    @Test("another base keeps its own series and does not collide with New Group")
    func anotherBaseKeepsItsOwnSeriesAndDoesNotCollideWithNewGroup() {
        let copies = [group("a", "New Group"), group("b", "New Group 2")]
        #expect(GroupNaming.freshName(in: copies, base: "Chrome") == "Chrome")
        let ordinary = [group("c", "Chrome")]
        #expect(GroupNaming.freshName(in: ordinary) == "New Group")
    }
}
