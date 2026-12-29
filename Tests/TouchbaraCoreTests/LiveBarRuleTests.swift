import Testing

@testable import TouchbaraCore

/// The rules that decide what the live bar draws beside an app view and during an open Edit Bar session. Both are pure:
/// the caller says whether the Edit Bar is open, what its session reserved and how many items the layer dropped.
@Suite("Live bar rules")
struct LiveBarRuleTests {
    /// One row of the switch table: whether the Edit Bar is open, whether its session draws the group switch, and
    /// whether the live bar may draw the switch.
    struct SwitchRow: CustomStringConvertible {
        let isEditing: Bool
        let sessionDrawsSwitch: Bool
        let allowed: Bool

        var description: String {
            "editing \(isEditing), session draws the switch \(sessionDrawsSwitch), allowed \(allowed)"
        }
    }

    /// The switch table. Outside an edit the bar follows its views, so the session does not matter there.
    static let switchRows: [SwitchRow] = [
        SwitchRow(isEditing: false, sessionDrawsSwitch: false, allowed: true),
        SwitchRow(isEditing: false, sessionDrawsSwitch: true, allowed: true),
        // An open edit draws the switch only when its session reserved room for one. An app view that comes to the
        // front during the edit adds no switch, so the bar never draws over items the editor placed.
        SwitchRow(isEditing: true, sessionDrawsSwitch: false, allowed: false),
        SwitchRow(isEditing: true, sessionDrawsSwitch: true, allowed: true)
    ]

    /// Input: each row of `switchRows`. Expected: the live bar may draw the switch exactly when the row says so.
    /// Why: an edit session reserves its room once, when it starts, so the bar must not add an unreserved switch.
    @Test(
        "the live bar draws the switch during an edit only when the session reserved room for it",
        arguments: LiveBarRuleTests.switchRows)
    func switchFollowsTheEdit(_ row: SwitchRow) {
        let allowed = LiveBarRule.allowsSwitch(
            isEditing: row.isEditing, sessionDrawsSwitch: row.sessionDrawsSwitch)
        #expect(allowed == row.allowed, "\(row)")
    }

    /// One row of the drop table: how many items the layer dropped, whether the layer draws an app view, and the count
    /// the bar reports.
    struct DropRow: CustomStringConvertible {
        let layerDropped: Int
        let drawsAppView: Bool
        let expected: Int

        var description: String {
            "layer dropped \(layerDropped), draws an app view \(drawsAppView), expected \(expected)"
        }
    }

    /// The drop table. A group reports what its layout dropped, and an app view reports none.
    static let dropRows: [DropRow] = [
        DropRow(layerDropped: 0, drawsAppView: false, expected: 0),
        DropRow(layerDropped: 2, drawsAppView: false, expected: 2),
        DropRow(layerDropped: 0, drawsAppView: true, expected: 0),
        DropRow(layerDropped: 3, drawsAppView: true, expected: 0)
    ]

    /// Input: each row of `dropRows`. Expected: the reported count is the layer's own count for a group, and zero
    /// for an app view. Why: an app view overflows into pages that the More turns, so none of its items is dropped.
    @Test(
        "an app view reports no dropped items, and a group reports what its layer dropped",
        arguments: dropRows)
    func droppedCountFollowsTheView(_ row: DropRow) {
        let reported = LiveBarRule.droppedCount(
            layerDropped: row.layerDropped, drawsAppView: row.drawsAppView)
        #expect(reported == row.expected, "\(row)")
    }
}
