import Testing

@testable import TouchbaraCore

/// The group id of `text`. A text that is not an id fails the test loudly and names it, so a typo in a test
/// id cannot pass quietly as nil.
private func groupID(_ text: String) throws -> GroupID {
    try #require(GroupID(text), "'\(text)' is not a group id")
}

/// The group ids of `texts`, in the order given.
private func groupIDs(_ texts: [String]) throws -> [GroupID] {
    try texts.map { try groupID($0) }
}

/// One group with the id of `id`, the name of `name` and the symbol of `symbol`, holding no items at all.
private func makeGroup(
    id: String, name: String, symbol: String = BarGroup.defaultSymbol
) throws -> BarGroup {
    BarGroup(id: try groupID(id), name: name, symbol: symbol, items: [])
}

/// `count` groups with the ids "g1" up to "g<count>" and the names "Group 1" up to "Group <count>", in order.
private func numberedGroups(_ count: Int) throws -> [BarGroup] {
    try (1...count).map { index in
        BarGroup(id: try groupID("g\(index)"), name: "Group \(index)", items: [])
    }
}

/// The picker entries of `groups`, with the group `current` marked as the one the picker shows.
private func pickerEntries(_ groups: [BarGroup], current: GroupID) -> [GroupPickerEntry] {
    GroupPicker.entries(groups: groups, current: current)
}

/// The group rows of the picker: one entry per group in config order, with the icon names to try and the
/// group the picker marks.
@Suite("The group rows of the picker")
struct GroupPickerEntriesTests {
    /// Input: the groups `a`, `b` and `c`, named Alpha, Beta and Gamma, with the symbols star, hammer and
    /// globe, and `b` as current. Expected: three entries in config order, the ids and the titles as given,
    /// each row holding its own symbol and the default icon behind it, and `isCurrent` of `[false, true,
    /// false]`. Why: the picker offers every group in the order the config keeps it, names it as the file
    /// names it, and marks the one the bar shows.
    @Test("three groups give three rows with the second one marked")
    func threeGroupsGiveThreeRowsWithTheSecondOneMarked() throws {
        let groups = [
            try makeGroup(id: "a", name: "Alpha", symbol: "star"),
            try makeGroup(id: "b", name: "Beta", symbol: "hammer"),
            try makeGroup(id: "c", name: "Gamma", symbol: "globe")
        ]
        let current = try groupID("b")
        let entries = pickerEntries(groups, current: current)
        let ids = try groupIDs(["a", "b", "c"])
        #expect(entries.map(\.id) == ids)
        #expect(entries.map(\.title) == ["Alpha", "Beta", "Gamma"])
        #expect(
            entries.map(\.symbolCandidates) == [
                ["star", BarGroup.defaultSymbol],
                ["hammer", BarGroup.defaultSymbol],
                ["globe", BarGroup.defaultSymbol]
            ])
        #expect(entries.map(\.isCurrent) == [false, true, false])
        #expect(entries.filter(\.isCurrent).count == 1)
    }

    /// Input: one group whose symbol is "". Expected: `["square.grid.2x2"]`. Why: a group with no icon of
    /// its own is drawn with the default icon, and there is no first name to try in front of it.
    @Test("a group with no symbol is offered the default icon only")
    func aGroupWithNoSymbolIsOfferedTheDefaultIconOnly() throws {
        let groups = [try makeGroup(id: "a", name: "Blank", symbol: "")]
        let entries = pickerEntries(groups, current: try groupID("a"))
        #expect(entries.map(\.symbolCandidates) == [[BarGroup.defaultSymbol]])
    }

    /// Input: one group whose symbol is "no.such.symbol". Expected: that name first and the default icon
    /// second. Why: Core keeps the name it was given and only adds the fallback, since only the app can tell
    /// which SF Symbol names the system knows.
    @Test("an unknown symbol is kept with the default icon behind it")
    func anUnknownSymbolIsKeptWithTheDefaultIconBehindIt() throws {
        let groups = [try makeGroup(id: "a", name: "Odd", symbol: "no.such.symbol")]
        let entries = pickerEntries(groups, current: try groupID("a"))
        #expect(entries.map(\.symbolCandidates) == [["no.such.symbol", BarGroup.defaultSymbol]])
    }

    /// Input: three groups with `GroupID.appView` as current, which is the app view and is not one of them.
    /// Expected: no entry marked and every group still listed. Why: the picker shows the groups the bar can
    /// switch to whatever the app view shows, and it marks nothing rather than guessing a group.
    @Test("the app view as current marks no entry and lists every group")
    func theAppViewAsCurrentMarksNoEntryAndListsEveryGroup() throws {
        let groups = [
            try makeGroup(id: "a", name: "Alpha", symbol: "star"),
            try makeGroup(id: "b", name: "Beta", symbol: "hammer"),
            try makeGroup(id: "c", name: "Gamma", symbol: "globe")
        ]
        let ids = try groupIDs(["a", "b", "c"])
        let entries = pickerEntries(groups, current: GroupID.appView)
        #expect(entries.count == 3)
        #expect(entries.allSatisfy { $0.isCurrent == false })
        #expect(entries.map(\.id) == ids)
    }

    /// Input: three groups with `gone` as current, a group that is not in the list. Expected: no entry
    /// marked, three entries and no failure. Why: a selected group that left the list must not crash the
    /// picker, and it leaves the picker without a marked row.
    @Test("a current group that is not in the list marks no entry")
    func aCurrentGroupThatIsNotInTheListMarksNoEntry() throws {
        let groups = [
            try makeGroup(id: "a", name: "Alpha", symbol: "star"),
            try makeGroup(id: "b", name: "Beta", symbol: "hammer"),
            try makeGroup(id: "c", name: "Gamma", symbol: "globe")
        ]
        let entries = pickerEntries(groups, current: try groupID("gone"))
        #expect(entries.count == 3)
        #expect(entries.allSatisfy { $0.isCurrent == false })
    }

    /// Input: no groups at all. Expected: `[]`. Why: the picker has no group to offer, so it shows nothing.
    @Test("no groups give no entries")
    func noGroupsGiveNoEntries() throws {
        let entries = pickerEntries([], current: GroupID.appView)
        #expect(entries == [])
    }

    /// Input: eight groups, inside the limit of sixteen (GroupLimitSixteenTests checks sixteen). Expected: eight
    /// entries in the order of the groups, with the ids and the titles of each one. Why: the picker offers every
    /// group a config can hold, and one entry per group in config order.
    @Test("eight groups give eight entries in order")
    func eightGroupsGiveEightEntriesInOrder() throws {
        let groups = try numberedGroups(8)
        let entries = pickerEntries(groups, current: GroupID.appView)
        #expect(entries.count == 8)
        #expect(entries.map(\.id) == groups.map(\.id))
        #expect(entries.map(\.title) == (1...8).map { "Group \($0)" })
    }

    /// Input: one group named "Visual Studio Code Tools", 24 characters, which is the longest name a config
    /// allows (`GroupLimits.nameLengthRange`). Expected: the title holds all 24 characters, not a shortened
    /// form. Why: Core hands the name over as the file keeps it, so shortening would be a decision the
    /// picker has no business making.
    @Test("a name of the longest length stays whole in the title")
    func aNameOfTheLongestLengthStaysWholeInTheTitle() throws {
        let name = "Visual Studio Code Tools"
        #expect(name.count == 24)
        let groups = [try makeGroup(id: "code", name: name, symbol: "hammer")]
        let entries = pickerEntries(groups, current: try groupID("code"))
        #expect(entries.first?.title == name)
    }

    /// Input: the groups `a`, `b` and `c` with `b` as current, and the three entries written by hand with
    /// `GroupPickerEntry(id:title:symbolCandidates:isCurrent:)`. Expected: the two arrays are equal. Why:
    /// every field of a row is checked at once, so a row that mixes up the name, the icon or the mark is
    /// caught as a whole.
    @Test("the rows are the entries written by hand")
    func theRowsAreTheEntriesWrittenByHand() throws {
        let groups = [
            try makeGroup(id: "a", name: "Alpha", symbol: "star"),
            try makeGroup(id: "b", name: "Beta", symbol: "hammer"),
            try makeGroup(id: "c", name: "Gamma", symbol: "globe")
        ]
        let a = try groupID("a")
        let b = try groupID("b")
        let c = try groupID("c")
        let fallback = BarGroup.defaultSymbol
        let wanted = [
            GroupPickerEntry(id: a, title: "Alpha", symbolCandidates: ["star", fallback], isCurrent: false),
            GroupPickerEntry(id: b, title: "Beta", symbolCandidates: ["hammer", fallback], isCurrent: true),
            GroupPickerEntry(id: c, title: "Gamma", symbolCandidates: ["globe", fallback], isCurrent: false)
        ]
        #expect(pickerEntries(groups, current: b) == wanted)
    }
}
