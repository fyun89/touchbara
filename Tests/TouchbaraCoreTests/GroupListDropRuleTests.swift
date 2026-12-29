import Testing

@testable import TouchbaraCore

/// The config of `count` groups in menu order: ids "g0" to "g<count - 1>", names "G0" and up, and one
/// 100 point button in each group. Input: a count from 1 to the most groups the config allows
/// (`GroupLimits.countRange`). Expected: the groups in that order. Why: the drop tests move real group ids
/// through `EditSession.moveGroup`, so a place the rule answers is checked on the draft a person would see.
private func groupsConfig(count: Int) -> ConfigDocument {
    let groups = (0..<count).map { index in
        let items = [EditFixtures.button("g\(index)-button")]
        return BarGroup(id: GroupID("g\(index)")!, name: "G\(index)", items: items)
    }
    return ConfigDocument(barHeight: 40, groups: groups, unused: [])
}

/// A session on the first group of a `count`-group config, on a 1200 point bar. The test fails, and does not
/// crash, when the session cannot be made.
private func groupsSession(count: Int) throws -> EditSession {
    try EditFixtures.session(groupsConfig(count: count), layer: GroupID("g0")!, width: 1200)
}

/// The indices of the groups in the order a drop leaves them, as a person sees the list. The group at `source`
/// is dropped above the group at `row` of the list as it stands, or at the end when `row` is `count`, so it
/// ends directly above that group. A drop on the group's own row, or on the row just below it, leaves the
/// order as it was.
///
/// Input: a count, a source and a drop row, all in range. Expected: a permutation of `0..<count`. Why: the
/// order is read off the list, not computed with the arithmetic of the rule, so the rule is checked by what
/// it leads to.
private func orderAfterDrop(count: Int, source: Int, row: Int) throws -> [Int] {
    let unchanged = Array(0..<count)
    guard row != source, row != source + 1 else { return unchanged }
    var order = unchanged.filter { $0 != source }
    if row < count {
        let above = try #require(order.firstIndex(of: row))
        order.insert(source, at: above)
    } else {
        order.append(source)
    }
    return order
}

/// Checks one drop of the group at `source` above `row` on `session`, whose groups are in menu order. Input:
/// the session and the drop. Expected: nil when the drop leaves the order as it was, else a place that
/// `EditSession.moveGroup` accepts and a draft that holds the order the drop shows. Why: one check serves every
/// drop of the exhaustive test, and each failure names the drop it came from.
private func checkDrop(on session: EditSession, source: Int, row: Int) throws {
    let count = session.resultingConfig.groups.count
    let ids = session.resultingConfig.groups.map(\.id)
    let order = try orderAfterDrop(count: count, source: source, row: row)
    let answer = GroupListDropRule.place(moving: source, droppedAbove: row, count: count)
    let drop = "count \(count), source \(source), row \(row)"
    guard order != Array(0..<count) else {
        #expect(answer == nil, "a drop that leaves the order as it was is no move (\(drop))")
        return
    }
    guard let place = answer else {
        Issue.record("a drop that moves the group is refused (\(drop))")
        return
    }
    var moved = session
    #expect(moved.moveGroup(ids[source], to: place) == .applied, "moveGroup takes the place (\(drop))")
    let shown = moved.resultingConfig.groups.map(\.id)
    #expect(shown == order.map { ids[$0] }, "the order is the one the drop shows (\(drop))")
}

/// The answer of the group list's drop rule: nil for a drop that leaves the groups as they stand, or for an
/// input outside the list, and otherwise the index `EditSession.moveGroup` takes to put the group where the
/// drop shows it.
@Suite("Group list drop rule")
struct GroupListDropRuleTests {
    /// Input: every count of groups the config allows (`GroupLimits.countRange`), every source row of the list, and
    /// every drop row from 0 to the count, which is every drop a list of that count can take. Expected: each drop
    /// passes `checkDrop`, so a drop that leaves the order as it was answers nil, and any other drop answers a place
    /// that moves the group to the order shown. Why: an arithmetic slip at any one of these drops fails here, and no
    /// single example catches every one of them.
    @Test("every drop of every count the config allows lands where the person sees it, or nowhere")
    func everyDropLandsWhereThePersonSeesIt() throws {
        for count in 1...GroupLimits.countRange.upperBound {
            let session = try groupsSession(count: count)
            for source in 0..<count {
                for row in 0...count {
                    try checkDrop(on: session, source: source, row: row)
                }
            }
        }
    }

    /// Input: a list of four groups, and the group at row 2 dropped above row 2, its own row. Expected: nil.
    /// Why: a drop onto the place the group already holds moves nothing, so the drop line is not drawn and the
    /// drop is refused.
    @Test("a drop on the group's own row leaves it in place")
    func aDropOnTheGroupsOwnRowLeavesItInPlace() {
        #expect(GroupListDropRule.place(moving: 2, droppedAbove: 2, count: 4) == nil)
    }

    /// Input: a list of four groups, and the group at row 2 dropped above row 3, the row just below it.
    /// Expected: nil. Why: the line above the next row is the same place as the group's own, so the drop is no
    /// move.
    @Test("a drop on the row just below the group leaves it in place")
    func aDropOnTheRowJustBelowTheGroupLeavesItInPlace() {
        #expect(GroupListDropRule.place(moving: 2, droppedAbove: 3, count: 4) == nil)
    }

    /// Input: a list of four groups, and the first group dropped above row 3. Expected: 2. Why: the group leaves
    /// its place first, so the row at 3 stands at 2 in the rest of the list, and the group lands directly above
    /// that row, at 2.
    @Test("a drop below the group lands one place higher than the row it was dropped above")
    func aDropBelowTheGroupLandsOnePlaceHigher() {
        #expect(GroupListDropRule.place(moving: 0, droppedAbove: 3, count: 4) == 2)
    }

    /// Input: a list of four groups, and the last group dropped above row 1. Expected: 1. Why: the row stands
    /// above the group's place, so lifting the group out leaves the row's index as it was.
    @Test("a drop above a row higher in the list lands at that row's index")
    func aDropAboveARowHigherInTheListLandsAtThatRow() {
        #expect(GroupListDropRule.place(moving: 3, droppedAbove: 1, count: 4) == 1)
    }

    /// Input: a list of four groups, and the first group dropped at the end, row 4. Expected: 3, the last index.
    /// Why: the end of the list is a drop place too, and the group takes the last index once it has lifted out.
    @Test("a drop at the end of the list lands the group last")
    func aDropAtTheEndOfTheListLandsTheGroupLast() {
        #expect(GroupListDropRule.place(moving: 0, droppedAbove: 4, count: 4) == 3)
    }

    /// Input: a list of four groups, and the last group dropped at the end, row 4. Expected: nil. Why: the last
    /// group is already last, so a drop at the end changes nothing.
    @Test("a drop of the last group at the end of the list leaves it in place")
    func aDropOfTheLastGroupAtTheEndLeavesItInPlace() {
        #expect(GroupListDropRule.place(moving: 3, droppedAbove: 4, count: 4) == nil)
    }

    /// Input: a list of one group, dropped above row 0 and above row 1. Expected: nil both times. Why: a
    /// one-group list has one place, so no drop moves its group.
    @Test("a one-group list takes no move")
    func oneGroupListTakesNoMove() {
        #expect(GroupListDropRule.place(moving: 0, droppedAbove: 0, count: 1) == nil)
        #expect(GroupListDropRule.place(moving: 0, droppedAbove: 1, count: 1) == nil)
    }

    /// Input: lists of one to the most groups the config allows (`GroupLimits.countRange`), each given a source below
    /// 0, a source at the count, a row below 0, and a row past the end, and an empty list with a drop at row 0.
    /// Expected: nil for every one. Why: a source or a row outside the list is no drop, and the rule reads no index
    /// the list does not hold.
    @Test("a source or a row outside the list, or an empty list, takes no drop")
    func anInputOutsideTheListTakesNoDrop() {
        for count in 1...GroupLimits.countRange.upperBound {
            let outside: [(source: Int, row: Int)] = [(-1, 0), (count, 0), (0, -1), (0, count + 1)]
            for (source, row) in outside {
                let answer = GroupListDropRule.place(moving: source, droppedAbove: row, count: count)
                #expect(answer == nil, "count \(count), source \(source), row \(row)")
            }
        }
        #expect(GroupListDropRule.place(moving: 0, droppedAbove: 0, count: 0) == nil)
    }
}

/// The index a row takes once it has lifted out of its list. The Displayed move rule and the group list rule
/// share it, so the two count a place the same way.
@Suite("Reorder place")
struct ReorderPlaceTests {
    /// Input: a row moved from 0 to above row 3, from 3 to above row 1, and from 2 onto its own row 2. Expected:
    /// 2, 1 and 2. Why: a row dropped below its own place lands one place earlier, because it lifts out first,
    /// and a row dropped above a higher row lands where that row stands.
    @Test("a row takes the index of the place it is dropped at, counted after it lifts out")
    func aRowTakesThePlaceCountedAfterItLiftsOut() {
        #expect(ReorderPlace.finalIndex(moving: 0, droppedAbove: 3) == 2)
        #expect(ReorderPlace.finalIndex(moving: 3, droppedAbove: 1) == 1)
        #expect(ReorderPlace.finalIndex(moving: 2, droppedAbove: 2) == 2)
    }
}
