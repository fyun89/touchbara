import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The group ids of `texts`, in the order given. A text that is not an id fails the test loudly and names
/// it, so a typo in a test id cannot pass quietly as nil.
private func tabGroupIDs(_ texts: [String]) throws -> [GroupID] {
    try texts.map { try #require(GroupID($0), "'\($0)' is not a group id") }
}

/// The tab frames of the groups `ids`, each with the name width of `widths[i]`, in a bar `bar` points wide.
private func frames(_ ids: [String], widths: [CGFloat], bar: CGFloat) throws -> [GroupTabFrame] {
    GroupTabs.layout(ids: try tabGroupIDs(ids), nameWidths: widths, barWidth: bar)
}

/// The rules of the group tab strip the Edit Bar draws on the top edge of the bar: when the strip shows, how
/// a group name is cut, where every tab sits, and which tab Command-1 to Command-9 choose. Every width here
/// is a whole number of points, so the frames are compared with `==`.
@Suite("The rules of the edit mode group tab strip")
struct GroupTabsTests {
    /// Input: `GroupTabs.height`. Expected: 22 points. Why: the strip is a 22 pt row on the top edge of the
    /// bar, so it lifts the bar row and the popup by 22 pt and by nothing else.
    @Test("the strip is twenty two points tall")
    func heightIsTwentyTwoPoints() {
        #expect(GroupTabs.height == 22)
    }

    /// Input: 0, 1, 2 and 8 groups. Expected: `false` for 0 and for 1, `true` for 2 and for 8. Why: a strip
    /// of a single tab has nothing to switch to, so the bar hides it, and from two groups on every tab
    /// switches.
    @Test("the strip is hidden for one group and shown from two")
    func stripIsHiddenForOneGroupAndShownFromTwo() {
        for count in [0, 1] {
            #expect(GroupTabs.isShown(groupCount: count) == false, "nothing to switch: \(count)")
        }
        for count in [2, 8] {
            #expect(GroupTabs.isShown(groupCount: count) == true, "tabs to switch: \(count)")
        }
    }

    /// Input: the names "Coding" and "". Expected: both unchanged. Why: a name of twelve characters or fewer
    /// fits a tab as it is, and an empty name stays empty rather than being cut into an ellipsis.
    @Test("a short title is kept")
    func shortTitleIsKept() {
        #expect(GroupTabs.title(for: "Coding") == "Coding")
        #expect(GroupTabs.title(for: "") == "")
    }

    /// Input: "Twelve chars", twelve characters. Expected: unchanged. Why: twelve characters is the limit
    /// itself, and a title of exactly the limit is kept whole rather than cut with an ellipsis it has no use
    /// for.
    @Test("the title of exactly twelve characters is kept")
    func titleOfExactlyTwelveCharactersIsKept() {
        #expect("Twelve chars".count == 12)
        #expect(GroupTabs.title(for: "Twelve chars") == "Twelve chars")
    }

    /// Input: "Thirteen char", thirteen characters. Expected: "Thirteen cha…", twelve characters and one
    /// ellipsis. Why: a title one character over the limit is cut after its twelfth character and marked with
    /// a single U+2026, so the tab keeps its shape and the user sees where the name ends.
    @Test("the title of thirteen characters is cut with an ellipsis")
    func titleOfThirteenCharactersIsCutWithEllipsis() {
        #expect("Thirteen char".count == 13)
        #expect(GroupTabs.title(for: "Thirteen char") == "Thirteen cha…")
    }

    /// Input: thirteen "é", each one precomposed U+00E9 and two bytes in UTF-8. Expected: twelve "é" and an
    /// ellipsis, thirteen characters over twenty seven bytes. Why: the cut counts grapheme clusters and not
    /// bytes, so a wide latin name is cut after its twelfth letter and never in the middle of one.
    /// Input: twelve precomposed "é", the limit itself. Expected: unchanged. Why: a name of exactly the limit
    /// is kept whole, since the limit counts characters and not bytes.
    /// Input: twelve "e" each followed by U+0301, a combining acute accent, so each is two scalars and three
    /// bytes. Expected: unchanged. Why: the limit counts characters and not Unicode scalars, so a name of
    /// twelve accented letters is kept whole, where a count of its 24 scalars would cut it.
    @Test("the title cut counts characters and not bytes")
    func titleCutCountsCharactersNotBytes() {
        let name = String(repeating: "é", count: 13)
        #expect(name.utf8.count == 26)
        let title = GroupTabs.title(for: name)
        #expect(title == String(repeating: "é", count: 12) + "…")
        #expect(title.count == 13)
        #expect(title.utf8.count == 27)
        #expect(GroupTabs.title(for: String(repeating: "é", count: 12)) == String(repeating: "é", count: 12))
        let combining = String(repeating: "e\u{301}", count: 12)
        #expect(GroupTabs.title(for: combining) == combining)
    }

    /// Input: the groups `a` and `b` with the name widths 40 and 60 in a 600 point bar. Expected: two frames,
    /// the widths 68 and 88, both showing their names, and the x of the two 14 and 84. The strip is
    /// 68 + 88 + 2 = 158 points wide, within the 300 points half of the bar allows, so both names are kept.
    /// The strip is left aligned, so `a` starts at the edge inset, 14, and `b` sits 2 points after it at 84.
    /// Every frame is compared with a `GroupTabFrame` built by hand in the test. Why: the tabs run from the left
    /// edge of the bar, 2 points apart, and a tab wide enough for its name keeps it, so the whole frame is
    /// checked at once.
    @Test("two tabs with names start at the left edge inset")
    func twoTabsWithNamesStartAtTheLeftEdgeInset() throws {
        let ids = try tabGroupIDs(["a", "b"])
        let laid = try frames(["a", "b"], widths: [40, 60], bar: 600)
        #expect(laid.map(\.id) == ids)
        #expect(laid.map(\.width) == [68, 88])
        #expect(laid.map(\.showsName) == [true, true])
        #expect(laid.map(\.x) == [14, 84])
        let wanted = [
            GroupTabFrame(id: ids[0], x: BarMargins.edgeInset, width: 68, showsName: true),
            GroupTabFrame(id: ids[1], x: BarMargins.edgeInset + 68 + 2, width: 88, showsName: true)
        ]
        #expect(laid == wanted)
    }

    /// Input: the groups `a`, `b` and `c` with the name widths 70, 70 and 72 in a 600 point bar. Expected:
    /// three frames 98, 98 and 100 points wide, all showing their names, at x 14, 114 and 214, the strip running
    /// from the edge inset to 314. The strip is 98 + 98 + 100 + 2 * 2 = 300 points, exactly half of the bar, and a
    /// strip of exactly half keeps every name, since names drop only past half. Why: the boundary of the rule is
    /// the half itself, so a strip that fills it keeps its names.
    @Test("a strip of exactly half the bar keeps its names")
    func stripExactlyHalfTheBarKeepsNames() throws {
        let laid = try frames(["a", "b", "c"], widths: [70, 70, 72], bar: 600)
        #expect(laid.map(\.width) == [98, 98, 100])
        #expect(laid.map(\.showsName) == [true, true, true])
        #expect(laid.map(\.x) == [14, 114, 214])
    }

    /// Input: the groups `a`, `b` and `c` with the name widths 70, 70 and 73 in a 600 point bar. Expected:
    /// three frames 24 points wide and showing no name, at x 14, 40 and 66, the last one ending at 90.
    /// With names the strip is 98 + 98 + 101 + 2 * 2 = 301 points, one point more than half of the bar, so
    /// all three drop their names and the strip is laid out again as 3 * 24 + 2 * 2 = 76 points. Why: one
    /// point past the half is already too wide, and one named tab beside icon only tabs reads worse than
    /// three alike icons.
    @Test("a strip one point over half the bar drops the names on all tabs")
    func stripOnePointOverHalfDropsNamesOnAllTabs() throws {
        let ids = try tabGroupIDs(["a", "b", "c"])
        let laid = try frames(["a", "b", "c"], widths: [70, 70, 73], bar: 600)
        #expect(laid.map(\.id) == ids)
        #expect(laid.map(\.width) == [24, 24, 24])
        #expect(laid.map(\.showsName) == [false, false, false])
        #expect(laid.map(\.x) == [14, 40, 66])
    }

    /// Input: eight groups with a name width of 90 each in a 600 point bar. Expected: eight frames 24 points
    /// wide and showing no name, the first at x 14, the edge inset, and the last at 196, so the last one ends at
    /// 220 and 26 points sit between neighbouring tab starts. With names the strip is 8 * 118 + 2 * 7 = 958 points,
    /// far past the 300 points of half the bar. Why: eight icon tabs need 8 * 24 + 2 * 7 = 206 points, which fits
    /// inside the 572 points between the two edge insets, so a bar of that width keeps eight icon tabs.
    @Test("eight icon tabs fit inside the bar")
    func eightIconTabsFitInsideTheBar() throws {
        let laid = try frames((1...8).map { "g\($0)" }, widths: Array(repeating: 90, count: 8), bar: 600)
        #expect(laid.count == 8)
        #expect(laid.allSatisfy { $0.width == 24 })
        #expect(laid.allSatisfy { $0.showsName == false })
        #expect(laid.map(\.x) == [14, 40, 66, 92, 118, 144, 170, 196])
        let first = try #require(laid.first)
        #expect(first.x >= BarMargins.edgeInset)
        let last = try #require(laid.last)
        #expect(last.x + last.width <= 600 - BarMargins.edgeInset)
    }

    /// Input: no ids and no name widths in a 600 point bar. Expected: `[]`. Why: no groups means no tabs, so
    /// the bar draws no strip and the caller has nothing to lay out.
    @Test("no groups give no frames")
    func noGroupsGivesNoFrames() throws {
        let laid = try frames([], widths: [], bar: 600)
        #expect(laid == [])
    }

    /// Input: the group `a` with a name width of 30 in a 600 point bar. Expected: one frame 58 points wide at
    /// x 14, the edge inset, showing its name, since 58 points is within the half of the bar. Why:
    /// the layout lays a single tab out as well as many, and it is `isShown` that decides whether one group
    /// draws the strip at all.
    @Test("one tab is laid out too")
    func oneTabIsLaidOutToo() throws {
        let laid = try frames(["a"], widths: [30], bar: 600)
        #expect(laid.map(\.width) == [58])
        #expect(laid.map(\.showsName) == [true])
        #expect(laid.map(\.x) == [BarMargins.edgeInset])
    }

    /// Input: three groups with name widths of 20 each, in bars 300, 600 and 900 points wide. Expected: the first
    /// tab at x 14, the edge inset, in every bar. Why: the bar's width sets only the names-drop threshold, so the
    /// first tab stays at the edge inset in every bar.
    @Test("the strip starts at the left edge inset in every bar width")
    func stripStartsAtTheLeftEdgeInsetInEveryBarWidth() throws {
        let bars: [CGFloat] = [300, 600, 900]
        for bar in bars {
            let laid = try frames(["a", "b", "c"], widths: [20, 20, 20], bar: bar)
            let first = try #require(laid.first)
            #expect(first.x == BarMargins.edgeInset, "a \(bar) point bar starts the strip at \(first.x)")
        }
    }

    /// Input: two groups with name widths of 0 in a 40 point bar. Expected: two icon tabs, 24 points wide, at x
    /// 14 and 40, so the second ends at 64, 24 points past the bar's right edge at 40. Why: the names drop, since
    /// two named tabs are 58 points and half the bar is 20. The icon strip is 50 points and is never clamped to
    /// fit, so a strip too wide for the bar runs off the right edge rather than being pulled back onto the bar.
    @Test("a strip too wide for the bar runs off the right edge and is not clamped")
    func stripTooWideForTheBarRunsOffTheRightEdge() throws {
        let laid = try frames(["a", "b"], widths: [0, 0], bar: 40)
        #expect(laid.map(\.showsName) == [false, false])
        #expect(laid.map(\.width) == [24, 24])
        #expect(laid.map(\.x) == [14, 40])
        let last = try #require(laid.last)
        #expect(last.x + last.width == 64)
        #expect(last.x + last.width > 40)
    }

    /// Input: "1", "8" and "3" with Command and 8, 8 and 3 groups. Expected: 0, 7 and 2. Why: Command-1 to
    /// Command-8 choose a tab by position and the position is zero based, so the first tab is 0 and the
    /// eighth is 7, and the key of the last of three groups is the third one.
    @Test("Command-1 to Command-8 choose the tab at that position")
    func commandOneToEightChooseTheTabAtThatPosition() {
        for digit in 1...8 {
            let chosen = GroupTabs.index(forKey: "\(digit)", command: true, groupCount: 8)
            #expect(chosen == digit - 1, "Command-\(digit) chose \(String(describing: chosen))")
        }
        #expect(GroupTabs.index(forKey: "1", command: true, groupCount: 8) == 0)
        #expect(GroupTabs.index(forKey: "8", command: true, groupCount: 8) == 7)
        #expect(GroupTabs.index(forKey: "3", command: true, groupCount: 3) == 2)
    }

    /// Input: "4" with 3 groups, "8" with 7 groups and "1" with no groups. Expected: nil every time. Why:
    /// a key above the group count names a tab that is not drawn, and the first key with no groups names
    /// nothing.
    @Test("a key above the group count chooses nothing")
    func aKeyAboveTheGroupCountChoosesNothing() {
        #expect(GroupTabs.index(forKey: "4", command: true, groupCount: 3) == nil)
        #expect(GroupTabs.index(forKey: "8", command: true, groupCount: 7) == nil)
        #expect(GroupTabs.index(forKey: "1", command: true, groupCount: 0) == nil)
    }

    /// Input: "9", "0", "12", "a" and "" with Command and eight groups, so no ninth tab is drawn. Expected: nil for
    /// all of them. Why: a ninth key on eight groups names no tab, and the zero, a letter, an empty string and two
    /// characters at once name none either. Command-9 on ten groups is checked in GroupLimitSixteenTests.
    @Test("keys outside one to nine choose nothing with eight groups")
    func keysOutsideOneToNineChooseNothingWithEightGroups() {
        #expect(GroupTabs.index(forKey: "9", command: true, groupCount: 8) == nil)
        #expect(GroupTabs.index(forKey: "0", command: true, groupCount: 8) == nil)
        #expect(GroupTabs.index(forKey: "a", command: true, groupCount: 8) == nil)
        #expect(GroupTabs.index(forKey: "", command: true, groupCount: 8) == nil)
        #expect(GroupTabs.index(forKey: "12", command: true, groupCount: 8) == nil)
    }

    /// Input: "1" and "8" with Command held down as false and eight groups. Expected: nil for both. Why: the
    /// key must carry Command to choose a tab, so a plain 1 types a 1 into the field being edited instead of
    /// switching the group.
    @Test("without Command no key chooses a tab")
    func withoutCommandNoKeyChoosesATab() {
        #expect(GroupTabs.index(forKey: "1", command: false, groupCount: 8) == nil)
        #expect(GroupTabs.index(forKey: "8", command: false, groupCount: 8) == nil)
    }

    /// Input: three groups and the app tab after them, so four tabs, with Command-4. Expected: the app tab, at
    /// position 3. Why: the app tab takes the next number while that is nine or lower, so a short list reaches the
    /// app tab from the keyboard. These cases are characterization tests: they pass on the merged popup, which already
    /// counts the app tab among its tabs.
    @Test("with three groups and the app tab, Command-4 chooses the app tab")
    func commandFourChoosesTheAppTabAfterThreeGroups() {
        let tabs = 3 + 1
        #expect(GroupTabs.index(forKey: "4", command: true, groupCount: tabs) == 3)
    }

    /// Input: the key cap minus one groups, eight of them, and the app tab after them, so nine tabs, with the key cap,
    /// Command-9. Expected: the app tab, at position 8. Why: the ninth key is the last key there is, and the app tab
    /// takes it while the list holds at most eight groups.
    @Test("with the key cap minus one groups and the app tab, Command-9 chooses the app tab")
    func commandNineChoosesTheAppTabAfterEightGroups() {
        let groups = GroupLimits.commandKeyRange.upperBound - 1
        let key = "\(GroupLimits.commandKeyRange.upperBound)"
        #expect(GroupTabs.index(forKey: key, command: true, groupCount: groups + 1) == groups)
    }

    /// Input: nine groups with the app tab after them, and the full list of the group limit with the app tab after it,
    /// each with Command-1 to Command-9. Expected: the first nine groups, at positions 0 to 8, and no key for the app
    /// tab at the position after them. Why: with nine or more groups the app tab has no key and is reached by click,
    /// and the first nine groups keep their keys.
    @Test(
        "with the key cap or more groups, no key chooses the app tab and the first nine groups keep their keys"
    )
    func noKeyChoosesTheAppTabWhenThereAreNineOrMoreGroups() {
        for groups in [GroupLimits.commandKeyRange.upperBound, GroupLimits.countRange.upperBound] {
            let tabs = groups + 1
            let chosen = GroupLimits.commandKeyRange.map { digit in
                GroupTabs.index(forKey: "\(digit)", command: true, groupCount: tabs)
            }
            #expect(chosen == Array(0..<GroupLimits.commandKeyRange.count).map { Optional($0) })
            #expect(!chosen.contains(Optional(groups)), "the app tab at \(groups) has no key")
        }
    }
}
