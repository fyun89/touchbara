import Testing

@testable import TouchbaraCore

/// The group rows of the status menu: config order, one key equivalent each, the selected group checked.
@Suite("The group rows of the status menu")
struct GroupMenuEntriesTests {
    /// The two prebuilt groups, in menu order.
    static let prebuilt = PrebuiltGroups.all
    /// The id `design`, which no group of the fixtures has.
    static let design = GroupID("design")!

    /// `count` groups with the ids "g1" up to "g<count>" and the names "Group 1" up to "Group <count>". The ids
    /// are made by hand, so a test can go past the groups a config holds (`GroupLimits.countRange`).
    static func groups(_ count: Int) -> [BarGroup] {
        (1...count).map { index in
            BarGroup(id: GroupID("g\(index)")!, name: "Group \(index)", items: [])
        }
    }

    /// The rows of the two prebuilt groups for `selected`, with `editing` as given.
    static func rows(_ selected: GroupID, editing: Bool) -> [GroupMenuEntry] {
        GroupMenuEntries.make(groups: Self.prebuilt, selected: selected, editing: editing)
    }

    /// Input: the two prebuilt groups with `media-keys` selected. Expected: two rows in config order, keyed
    /// "1" and "2", the second one checked and both enabled. Why: the menu offers every group in the order
    /// the config keeps it, marks the one the bar shows, and lets the user choose the other one.
    @Test("two groups give two rows with keys 1 and 2 and the selected group checked")
    func twoGroupsGiveKeysAndOneCheck() {
        let entries = Self.rows(PrebuiltGroups.mediaKeys.id, editing: false)
        #expect(entries.map(\.title) == ["Function Keys", "Media Keys"])
        #expect(entries.map(\.id) == Self.prebuilt.map(\.id))
        #expect(entries.map(\.keyEquivalent) == ["1", "2"])
        #expect(entries.map(\.isChecked) == [false, true])
        #expect(entries.allSatisfy { $0.isEnabled })
    }

    /// Input: the two prebuilt groups while editing. Expected: the same two rows, every one disabled. Why:
    /// while the bar is edited the group changes in the edit popup only, so a click on a menu row would do
    /// nothing.
    @Test("editing disables every group row")
    func editingDisablesEveryRow() {
        let entries = Self.rows(PrebuiltGroups.functionKeys.id, editing: true)
        #expect(entries.count == 2)
        #expect(entries.allSatisfy { $0.isEnabled == false })
        #expect(entries.first?.isChecked == true)
    }

    /// Input: one group, selected. Expected: one row, checked, with the key "1". Why: a config with one
    /// group still shows it in the menu, and the first group takes the first key.
    @Test("one group gives one checked row with the key 1")
    func oneGroupGivesOneCheckedRow() {
        let only = Self.prebuilt[0]
        let entries = GroupMenuEntries.make(groups: [only], selected: only.id, editing: false)
        #expect(entries.count == 1)
        #expect(entries.first?.keyEquivalent == "1")
        #expect(entries.first?.isChecked == true)
    }

    /// Input: eight groups. Expected: the keys "1" to "8" in order. Why: each group gets the key of its position
    /// in the list, and eight groups all fall within the nine keys.
    @Test("eight groups get the keys 1 to 8")
    func eightGroupsGetKeysOneToEight() {
        let entries = GroupMenuEntries.make(groups: Self.groups(8), selected: Self.design, editing: false)
        #expect(entries.map(\.keyEquivalent) == ["1", "2", "3", "4", "5", "6", "7", "8"])
    }

    /// Input: ten groups. Expected: nine keys and "" for the tenth. Why: only the first nine groups take a Command
    /// key (`GroupLimits.commandKeyRange`), so the tenth group is still listed, without one.
    @Test("a tenth group gets no key equivalent")
    func tenthGroupGetsNoKey() {
        let entries = GroupMenuEntries.make(groups: Self.groups(10), selected: Self.design, editing: false)
        #expect(entries.count == 10)
        #expect(entries.last?.keyEquivalent == "")
        #expect(entries.last?.title == "Group 10")
    }

    /// Input: the two prebuilt groups with the id `design`, which no group has. Expected: nothing checked.
    /// Why: a selected group that is not in the config leaves the menu without a check mark instead of
    /// guessing one.
    @Test("an unknown selected id checks no row")
    func unknownSelectedChecksNone() {
        #expect(Self.rows(Self.design, editing: false).allSatisfy { $0.isChecked == false })
    }

    /// Input: a group with no symbol. Expected: the default icon name only. Why: the menu draws the icon
    /// the same way the bar does, so a group with no icon of its own shows the default one.
    @Test("a group with no symbol gives the default icon name only")
    func emptySymbolGivesDefaultCandidate() {
        let blank = BarGroup(id: GroupID("blank")!, name: "Blank", symbol: "", items: [])
        let entries = GroupMenuEntries.make(groups: [blank], selected: blank.id, editing: false)
        #expect(entries.first?.symbolCandidates == [BarGroup.defaultSymbol])
    }

    /// Input: no groups at all. Expected: no rows. Why: the menu has no group block to show, so it shows
    /// nothing.
    @Test("no groups give no rows")
    func noGroupsGiveNoRows() {
        let entries = GroupMenuEntries.make(groups: [], selected: Self.design, editing: false)
        #expect(entries == [])
    }
}
