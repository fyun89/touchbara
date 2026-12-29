import CoreGraphics

/// One group tab of the strip the Edit Bar draws on the top edge of the bar: the group the tab switches to,
/// the width it takes, the x of its left edge and whether it shows the group name. Pure data: the app view
/// draws the frames `GroupTabs.layout` returns and adds no rule of its own.
public struct GroupTabFrame: Equatable, Sendable {
    /// The group the tab switches to.
    public let id: GroupID
    /// The x of the tab's left edge in bar points. The first tab of a strip sits at `BarMargins.edgeInset`, and a
    /// strip too wide for the bar runs past the bar's right edge, since the layout never clamps the strip.
    public let x: CGFloat
    /// The width the tab takes in bar points: a tab with a name is 28 points plus its name, an icon tab 24.
    public let width: CGFloat
    /// True when the tab shows the group name beside its icon, and false when it shows the icon alone.
    public let showsName: Bool
}

/// The rules of the group tab strip the Edit Bar draws on the top edge of the bar: when the strip shows, how
/// a group name is cut, where every tab sits, and which tab Command-1 to Command-9 choose. Pure: the caller
/// passes the group ids, the measured name widths and the bar width, so the rules hold without a bar, a view
/// or a clock.
public enum GroupTabs {
    /// The height of the strip in points. The bar and the popup lift by it and by nothing else.
    public static let height: CGFloat = 22

    /// The fewest groups the strip needs to be worth drawing: two, since one group has nothing to switch to.
    private static let minimumGroupCount = 2
    /// The width a tab's icon takes, a 12 pt symbol.
    public static let iconWidth: CGFloat = 12
    /// The padding a tab keeps at each of its two ends, 6 pt.
    public static let padding: CGFloat = 6
    /// The space between a tab's icon and its name, 4 pt.
    public static let nameGap: CGFloat = 4
    /// The space between two neighbouring tabs, 2 pt.
    private static let tabGap: CGFloat = 2
    /// The width of a tab with no name: its icon and its two paddings, 24 pt.
    private static let iconOnlyWidth: CGFloat = 24
    /// The most characters a tab shows of a group name before the name is cut, twelve.
    private static let titleLimit = 12
    /// The fixed part of a tab that shows its name: two paddings, the icon and the gap to the name, 28 pt.
    private static let nameChrome: CGFloat = iconWidth + 2 * padding + nameGap
    /// The share of the bar a strip with names may fill: a wider strip drops the name on every tab.
    private static let namedStripShare: CGFloat = 0.5
    /// The mark a cut title ends with, one ellipsis character U+2026 and nothing else.
    private static let ellipsis = "…"
    /// The lowest digit a tab key carries, Command-1 for the first tab.
    private static let firstKey = 1
    /// The highest digit a tab key carries, Command-9 for the ninth tab; a tab past the ninth has no key.
    private static let lastKey = GroupLimits.commandKeyRange.upperBound

    /// Whether the bar draws the strip at all. True from two groups on, and false for none and for a single
    /// group: a strip of one tab has nothing to switch to, so the bar hides it and the popup stays put.
    public static func isShown(groupCount: Int) -> Bool {
        groupCount >= minimumGroupCount
    }

    /// The name a tab shows. A name of twelve characters or fewer is kept whole; a longer one is cut after
    /// its twelfth character and marked with one ellipsis, so the tab keeps its shape and the user sees where
    /// the name ends. The count is of grapheme clusters and not of bytes, so a name of wide letters is cut
    /// after a whole letter, and an empty name stays empty rather than becoming an ellipsis.
    public static func title(for name: String) -> String {
        guard name.count > titleLimit else { return name }
        return String(name.prefix(titleLimit)) + ellipsis
    }

    /// The frames of the tabs of `ids`, one per id and in the order of `ids`, left to right and `tabGap`
    /// apart, with the whole strip left aligned so its first tab starts at `BarMargins.edgeInset`.
    ///
    /// `nameWidths` is parallel to `ids`: `nameWidths[i]` is the measured width of the title of `ids[i]`, the
    /// text `title(for:)` gives that group. A tab that shows its name is `nameChrome` plus that width. When
    /// the strip with names would be more than half of `barWidth` wide, the names drop on every tab: each
    /// frame is then `iconOnlyWidth` wide with `showsName` false, and the strip is laid out again with those
    /// widths. Exactly half keeps every name. Empty ids give no frames, and a strip too wide for the bar
    /// runs past the bar's right edge rather than being clamped.
    public static func layout(ids: [GroupID], nameWidths: [CGFloat], barWidth: CGFloat) -> [GroupTabFrame] {
        precondition(
            ids.count == nameWidths.count,
            "GroupTabs.layout got \(ids.count) ids and \(nameWidths.count) name widths: the counts differ."
        )
        guard !ids.isEmpty else { return [] }
        // The widths the tabs take with their names, the fixed part of the tab plus the measured name.
        let named = nameWidths.map { nameChrome + $0 }
        if stripWidth(widths: named) > barWidth * namedStripShare {
            let icons = Array(repeating: iconOnlyWidth, count: ids.count)
            return frames(ids: ids, widths: icons, showsName: false)
        }
        return frames(ids: ids, widths: named, showsName: true)
    }

    /// The zero based position of the tab Command-`characters` chooses, when it chooses one: a key of exactly
    /// one digit from 1 to 9 with Command held down, and that position below `groupCount`. Command-1 is the
    /// first tab, so the key gives the position it names less one, and Command-9 the ninth.
    ///
    /// Everything else chooses nothing and gives nil: no Command, 0, any key that is not one digit from 1 to 9,
    /// a letter, an empty string, more than one character at once, and a digit above `groupCount`.
    public static func index(forKey characters: String, command: Bool, groupCount: Int) -> Int? {
        guard command else { return nil }
        guard characters.count == 1, let digit = Int(characters), isTabKey(digit) else { return nil }
        let chosen = digit - firstKey
        return chosen < groupCount ? chosen : nil
    }

    /// Whether `digit` names a tab: one of Command-1 to Command-9 and nothing else, so 0, a letter and a
    /// number of more than one digit choose no tab.
    private static func isTabKey(_ digit: Int) -> Bool {
        (firstKey...lastKey).contains(digit)
    }

    /// The width a strip of `widths` tabs takes: every tab width added up, plus the gaps between the tabs,
    /// `tabGap` each and one gap fewer than there are tabs. No tabs give no width.
    private static func stripWidth(widths: [CGFloat]) -> CGFloat {
        guard !widths.isEmpty else { return 0 }
        return widths.reduce(0, +) + tabGap * CGFloat(widths.count - 1)
    }

    /// The frames of `widths`, one per width and in order, `tabGap` apart, left aligned so the first tab
    /// starts at `BarMargins.edgeInset`. `showsName` marks every frame the same way, since the names drop on all
    /// tabs or stay on all of them. The x of a frame is where the strip has reached, and it is never clamped, so
    /// a strip too wide for the bar runs off the right edge of the bar.
    private static func frames(ids: [GroupID], widths: [CGFloat], showsName: Bool) -> [GroupTabFrame] {
        var nextX = BarMargins.edgeInset
        var laid: [GroupTabFrame] = []
        laid.reserveCapacity(widths.count)
        for index in widths.indices {
            let width = widths[index]
            laid.append(GroupTabFrame(id: ids[index], x: nextX, width: width, showsName: showsName))
            nextX += width + tabGap
        }
        return laid
    }
}
