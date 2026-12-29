/// The width control of one item of an edit draft: what a resize bar answers about the width of one item, the
/// units the item takes, the label that names them and the width in points, the two ends a drag may move the
/// item to, and whether the item is Auto.
///
/// A control is a value of what the bar shows for one item right now. It reads one session and one id and
/// changes nothing, so a bar that redraws after an edit builds a new control and shows the new answer. An id
/// the shown group holds no item with has no control at all: among them the ids the bar draws itself,
/// "group-switch" and "pin", which are not items of a group, and the ids of the groups the bar does not show.
public struct WidthControl: Equatable, Sendable {
    /// The label the bar shows for the item: the units, then the width the item asks for in points, for
    /// example "4 units (82 pt)" and "1 unit (16 pt)". The points are the item's preferred width as
    /// `WidthUnits.pointText` writes it: a whole number without a decimal part, so a hand-set 75 point
    /// button reads "4 units (75 pt)", and a width with a decimal part keeps it, so a 40.5 point item reads
    /// "2 units (40.5 pt)".
    public let label: String
    /// True when a drag may narrow the item, which it may while the units sit above the bottom of the
    /// range of the kind, and false on that bottom, where a resize clamps into the range anyway.
    public let canDecrease: Bool
    /// True when a drag may widen the item, which it may only below both the top of the range of the kind and
    /// the widest units the bar has room for. False at either of those two ends, and false when the bar
    /// answers no maximum for the item.
    public let canIncrease: Bool
    /// True when the item holds an explicit width of its own, which is what the Auto mark is for: an item
    /// without one is Auto and takes the default width of its kind.
    public let isAutoEnabled: Bool
    /// The units the item takes on the edit grid, read back from the width it asks for, so an Auto item
    /// answers the units of the default width of its kind, and a hand-set width answers the units it is.
    public let units: Int

    /// Builds the control of the item `id` of `session`, or nil when the shown group holds no item with that
    /// id.
    ///
    /// Every answer is read from the draft, so a control says what the draft holds now: an item a resize
    /// widened answers the units of the width it holds, and an item whose width was taken back out answers
    /// no longer Auto-enabled. The two ends are counted beside each other rather than as one range, since
    /// the range of the kind is where a resize stops and the bar is where the room stops, and the maximum the
    /// bar answers can fall below the bottom of the range, so both are only ever compared.
    ///
    /// - Parameters:
    ///   - session: the draft the item is read from, whose shown group is the group the bar shows.
    ///   - id: the id of the item on the shown group.
    /// - Returns: the control of the item, or nil when the shown group holds no item with `id`.
    public init?(session: EditSession, id: String) {
        guard let item = session.items.first(where: { $0.id == id }) else { return nil }
        guard let itemUnits = session.widthUnits(of: id) else { return nil }
        let allowed = WidthUnits.unitRange(for: item.kind)
        label = Self.labelText(units: itemUnits, of: item)
        units = itemUnits
        canDecrease = itemUnits > allowed.lowerBound
        canIncrease = Self.canWiden(units: itemUnits, maxUnits: session.maxUnits(for: id), within: allowed)
        isAutoEnabled = item.explicitWidth != nil
    }

    /// The units written the way a bar says them: the number and the word that matches it, "1 unit" for one
    /// and "14 units" for any other number, so a count of one never reads "1 units".
    ///
    /// - Parameters:
    ///   - units: the number of units on the edit grid.
    public static func unitsText(_ units: Int) -> String {
        units == 1 ? "1 unit" : "\(units) units"
    }

    /// The label a control shows: the units in words, and in parentheses the width the item asks for in
    /// points, so a bar reads "4 units (82 pt)".
    ///
    /// - Parameters:
    ///   - units: the units the item takes now.
    ///   - item: the item of the shown group whose width the points name.
    private static func labelText(units: Int, of item: BarItem) -> String {
        "\(unitsText(units)) (\(pointsText(of: item, units: units)) pt)"
    }

    /// The points a label shows for one item: its preferred width, written by `WidthUnits.pointText`.
    /// So a 126 point slider reads "126", and a 40.5 point spacer reads "40.5", as its title does.
    ///
    /// A width that is not a finite number has no points of its own, so the label answers the width of
    /// `units` on the grid for it. Any finite width keeps its own text, however large.
    ///
    /// - Parameters:
    ///   - item: the item of the shown group whose width the points name.
    ///   - units: the units the item takes now, which answer the width of the grid for a width that is not
    ///     a finite number.
    private static func pointsText(of item: BarItem, units: Int) -> String {
        let preferred = item.width.preferred
        let points = preferred.isFinite ? preferred : WidthUnits.width(units: units)
        return WidthUnits.pointText(points)
    }

    /// Whether a drag may widen the item: below both the top of the range of the kind and the widest units
    /// the bar has room for.
    ///
    /// The two are compared as written and never built into a range, since `EditSession.maxUnits(for:)` can
    /// answer below the bottom of the range of the kind, as it does for a hand-set wide item, or above its
    /// top, and a range built from a bound that falls below the other one would trap.
    ///
    /// - Parameters:
    ///   - units: the units the item takes now.
    ///   - maxUnits: the widest units the bar has room for, or nil when the bar answers no maximum.
    ///   - allowed: the units the kind allows, the range a resize drag moves the item between.
    /// - Returns: true when a wider width is on, and false at either end and when the bar answers no maximum.
    private static func canWiden(units: Int, maxUnits: Int?, within allowed: ClosedRange<Int>) -> Bool {
        guard let widest = maxUnits else { return false }
        return units < min(widest, allowed.upperBound)
    }
}
