import Testing

@testable import TouchbaraCore

/// A session on `count` user groups "g1" to "gN", each with no item and shown on the first, on a 1200 point bar.
/// The test fails, and does not crash, when the session cannot be made.
private func session(groups count: Int) throws -> EditSession {
    let groups = try (1...count).map { number in
        BarGroup(id: try #require(GroupID("g\(number)")), name: "G\(number)", items: [])
    }
    let first = try #require(groups.first)
    return try EditFixtures.session(ConfigDocument(groups: groups), layer: first.id, width: 1200)
}

/// The one rule for adding a group, `EditSession.canAddGroup`. A list holds at most `GroupLimits.countRange` groups,
/// so a full list takes no group. `addGroup` and a restore read this rule, and the add control reads it through
/// `GroupControls`, so the three answer alike.
@Suite("Can add a group")
struct EditSessionCanAddGroupTests {
    /// Input: seven groups. Expected: `canAddGroup` is true. Why: a list one place under the limit has room for one
    /// more group.
    @Test("a list one place under the limit can take a group")
    func aListBelowTheLimitCanTakeAGroup() throws {
        let editing = try session(groups: GroupLimits.countRange.upperBound - 1)
        #expect(editing.canAddGroup)
    }

    /// Input: sixteen groups, the most `GroupLimits.countRange` allows. Expected: `canAddGroup` is false. Why: a
    /// seventeenth group would break the limit, so the full list takes none.
    @Test("a full list cannot take a group")
    func aFullListCannotTakeAGroup() throws {
        let editing = try session(groups: GroupLimits.countRange.upperBound)
        #expect(editing.canAddGroup == false)
    }

    /// Input: a list of seven groups, then of eight, each asked for `canAddGroup` and then for `addGroup()`.
    /// Expected: `canAddGroup` is true exactly when `addGroup()` adds a group. Why: the answer of the rule and the
    /// answer of the add are one rule, so a list that the rule calls full is one the add refuses.
    @Test("canAddGroup answers what addGroup() does at seven and at eight groups", arguments: [7, 8])
    func canAddGroupAnswersWhatAddGroupDoes(count: Int) throws {
        var editing = try session(groups: count)
        let answer = editing.canAddGroup
        let outcome = editing.addGroup()
        #expect(answer == (outcome != .refused(.tooManyGroups)))
    }
}
