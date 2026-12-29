import Testing

@testable import TouchbaraCore

/// The sixteen-group limit and the Command keys 1 to 9. A config holds up to sixteen groups. The first
/// nine groups take Command-1 to Command-9 in the status menu and on the edit tabs, and a group past the
/// ninth takes no key. Each test fails on the eight-group limit it replaces, except the layout check and
/// the picker checks. Those pass before and after the change, because the picker and the edit strip do not
/// read the limit; they pin sixteen, so a change to either is caught.
@Suite("Sixteen groups and the Command keys 1 to 9")
struct GroupLimitSixteenTests {
    /// `count` groups with the ids "g1" to "g<count>", named "Group 1" and up, holding no item.
    static func groups(_ count: Int) -> [BarGroup] {
        (1...count).map { index in
            BarGroup(id: GroupID("g\(index)")!, name: "Group \(index)", items: [])
        }
    }

    /// An edit session on `count` groups, shown on the first, on a 1200 point bar.
    static func editSession(groups count: Int) throws -> EditSession {
        let list = Self.groups(count)
        return try EditFixtures.session(ConfigDocument(groups: list), layer: list[0].id, width: 1200)
    }

    /// Input: the limit itself, `GroupLimits.countRange`. Expected: one to sixteen groups.
    /// Why: the limit raises the groups a config holds from eight to sixteen.
    @Test("a config holds one to sixteen groups")
    func aConfigHoldsOneToSixteenGroups() {
        #expect(GroupLimits.countRange == 1...16)
    }

    /// Input: fifteen groups, shown on the first. Expected: `canAddGroup` is true, and `addGroup()` adds a sixteenth
    /// group. Why: a list one place under the limit has room for one more group.
    @Test("a list of fifteen groups takes a sixteenth")
    func aListOfFifteenTakesASixteenth() throws {
        var editing = try Self.editSession(groups: 15)
        #expect(editing.canAddGroup)
        let outcome = editing.addGroup()
        #expect(outcome != .refused(.tooManyGroups))
        #expect(editing.resultingConfig.groups.count == 16)
    }

    /// Input: nine groups, the first shown as selected. Expected: the last group's key equivalent is "9". Why: the
    /// ninth group is the last one with a Command key, so the status menu shows Command-9 beside it.
    @Test("a ninth group gets the key 9")
    func aNinthGroupGetsTheKeyNine() {
        let list = Self.groups(9)
        let entries = GroupMenuEntries.make(groups: list, selected: list[0].id, editing: false)
        #expect(entries.last?.keyEquivalent == "9")
    }

    /// Input: sixteen groups in list order. Expected: the keys "1" to "9", then "" for each of the seven groups
    /// past the ninth. Why: only nine groups take a Command key, so the rest are listed in the menu without one.
    @Test("sixteen groups take the keys 1 to 9, and the seven past the ninth take none")
    func sixteenGroupsTakeNineKeysAndNoneAfter() {
        let list = Self.groups(16)
        let entries = GroupMenuEntries.make(groups: list, selected: list[0].id, editing: false)
        let expected = ["1", "2", "3", "4", "5", "6", "7", "8", "9"] + Array(repeating: "", count: 7)
        #expect(entries.map(\.keyEquivalent) == expected)
    }

    /// Input: "9" with Command held down, with nine groups and then with ten. Expected: 8, the ninth tab, both times.
    /// Why: Command-9 chooses the ninth tab of the edit strip, so the ninth group can be reached from the keyboard.
    @Test("Command-9 chooses the ninth tab of nine groups and of ten")
    func commandNineChoosesTheNinthTab() {
        #expect(GroupTabs.index(forKey: "9", command: true, groupCount: 9) == 8)
        #expect(GroupTabs.index(forKey: "9", command: true, groupCount: 10) == 8)
    }

    /// Input: each digit from "1" to "9" with Command held down, and sixteen groups. Expected: the tab one place below
    /// the digit. Why: the first nine tabs each have a Command key, and the key names its tab by position.
    @Test("Command-1 to Command-9 choose the tab at that position of sixteen")
    func commandOneToNineChooseTheTabAtThatPosition() {
        for digit in 1...9 {
            let chosen = GroupTabs.index(forKey: "\(digit)", command: true, groupCount: 16)
            #expect(chosen == digit - 1, "Command-\(digit) chose \(String(describing: chosen))")
        }
    }

    /// Input: a config of sixteen groups with unique ids and names. Expected: no rule is broken, so there is no reason
    /// to refuse it. Why: sixteen is the most groups a config holds, and the reader and the writer use the same limit.
    @Test("a config of sixteen groups breaks no rule")
    func aConfigOfSixteenGroupsBreaksNoRule() {
        #expect(ConfigDocument(groups: Self.groups(16)).ruleViolation == nil)
    }

    /// Input: a config of sixteen groups. Expected: `encoded()` writes it without a throw. Why: the writer refuses
    /// exactly what the reader refuses, so a sixteen-group file can be saved.
    @Test("a config of sixteen groups encodes")
    func aConfigOfSixteenGroupsEncodes() {
        do {
            _ = try ConfigDocument(groups: Self.groups(16)).encoded()
        } catch {
            Issue.record("encoded() refused a config of sixteen groups: \(error)")
        }
    }

    /// Input: a config of seventeen groups with unique ids and names. Expected: refused with "a config needs 1 to 16
    /// groups, found 17". Why: one more than the sixteen the limit allows is what the reader and the writer refuse.
    @Test("a config of seventeen groups is refused with the sixteen-group limit")
    func aConfigOfSeventeenGroupsIsRefused() {
        #expect(
            ConfigDocument(groups: Self.groups(17)).ruleViolation == "a config needs 1 to 16 groups, found 17"
        )
    }

    /// Input: fifteen groups, shown on the first, not read-only. Expected: the add control is enabled and shows no
    /// tooltip. Why: the add control reads the same rule as `addGroup()`, so a list of fifteen keeps the control on.
    @Test("the add control is enabled at fifteen groups and shows no tooltip")
    func addIsEnabledAtFifteenGroups() throws {
        let controls = GroupControls(session: try Self.editSession(groups: 15), isReadOnly: false)
        #expect(controls.canAdd)
        #expect(controls.addTooltip == nil)
    }

    /// Input: sixteen groups, not read-only. Expected: the add control is disabled with the tooltip "Up to 16 groups.".
    /// Why: the full-list note names the limit the list holds, so at sixteen groups it reads sixteen.
    @Test("sixteen groups disable the add control with the tooltip Up to 16 groups.")
    func sixteenGroupsGiveTheSixteenTooltip() throws {
        let controls = GroupControls(session: try Self.editSession(groups: 16), isReadOnly: false)
        #expect(controls.canAdd == false)
        #expect(controls.addTooltip == "Up to 16 groups.")
    }

    /// Input: sixteen tabs with 90 point names in a 1512 point bar, so the names drop. Expected: sixteen tabs, each
    /// 24 points wide and showing no name, the first at the edge inset and the last ending at 428, inside the bar.
    /// Why: the edit strip has to fit sixteen groups on the design bar. This check passes before the limit change
    /// too, because the strip layout does not read the limit.
    @Test("sixteen icon tabs fit inside a 1512 point bar")
    func sixteenIconTabsFitInsideTheBar() throws {
        let ids = try (1...16).map { try #require(GroupID("g\($0)")) }
        let laid = GroupTabs.layout(ids: ids, nameWidths: Array(repeating: 90, count: 16), barWidth: 1512)
        #expect(laid.count == 16)
        #expect(laid.allSatisfy { $0.showsName == false && $0.width == 24 })
        #expect(laid.first?.x == BarMargins.edgeInset)
        #expect(laid.last.map { $0.x + $0.width } == 428)
    }

    /// Input: a config of sixteen groups with unique ids and names, read from its file form. Expected: it is saved
    /// and read back as the same document, with all sixteen groups in order. Why: a save drops no group, so the file
    /// a person saves is the file the bar reads.
    @Test("a config of sixteen groups reads back whole")
    func aConfigOfSixteenGroupsReadsBackWhole() throws {
        let sixteen = (1...16).map { ConfigFixtures.group(id: "group-\($0)", name: "Group \($0)") }
        let json = #"{"version":2,"groups":["# + sixteen.joined(separator: ",") + #"]}"#
        let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(json)))
        #expect(document.groups.count == 16)
        let data = try document.encoded()
        #expect(ConfigParser.parse(data) == .document(document))
    }

    /// Input: sixteen groups with fn up and no editing. Expected: `true`. Why: a full config of sixteen still opens
    /// the picker, as a config of eight does.
    @Test("sixteen groups with fn up and no editing open the picker")
    func sixteenGroupsWithFnUpAndNoEditingOpenThePicker() {
        #expect(GroupPicker.canOpen(groupCount: 16, isFnHeld: false, isEditing: false) == true)
    }

    /// Input: sixteen groups, with the app view as the current entry. Expected: sixteen entries in the order of the
    /// groups, with the ids and the titles of each one. Why: the picker offers every group a config can hold, one
    /// entry per group in config order.
    @Test("sixteen groups give sixteen entries in order")
    func sixteenGroupsGiveSixteenEntriesInOrder() {
        let groups = Self.groups(16)
        let entries = GroupPicker.entries(groups: groups, current: GroupID.appView)
        #expect(entries.count == 16)
        #expect(entries.map(\.id) == groups.map(\.id))
        #expect(entries.map(\.title) == (1...16).map { "Group \($0)" })
    }
}
