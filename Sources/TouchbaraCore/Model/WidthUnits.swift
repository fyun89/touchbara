import CoreGraphics

/// The edit grid's unit, 22 points: a spacer's width plus the gap after it. This is the one home of the unit.
/// Every fixed width the grid offers is a whole number of units less one gap, so an item edge lands on a grid slat.
public enum WidthUnits {
    /// One grid unit in points: the plain spacer width plus the gap between items.
    public static let gridUnit: CGFloat = ItemDefaults.spacerWidth + BarMargins.gap

    /// The width of an item that spans `units` grid units, which is `units` times the unit less one gap.
    /// For example, 1 unit is 16 points and 3 units is 60 points.
    public static func width(units: Int) -> CGFloat {
        CGFloat(units) * gridUnit - BarMargins.gap
    }

    /// A width in points as the labels write it: a whole number without a trailing ".0" when it is one,
    /// otherwise its plain decimal, so 60 reads "60" and 40.5 reads "40.5". A width with no Int form (a
    /// whole number too large for Int, or one that is not finite) keeps its plain description, so the
    /// conversion never traps.
    ///
    /// - Parameters:
    ///   - points: the width in points.
    static func pointText(_ points: CGFloat) -> String {
        if let whole = Int(exactly: points) {
            return "\(whole)"
        }
        return "\(points)"
    }
}

extension WidthUnits {
    /// The units a button and a toggle take, 2 to 10, which is 38 to 214 points.
    static let controlUnits: ClosedRange<Int> = 2...10
    /// The units a slider takes, 6 to 20, which is 126 to 434 points.
    static let sliderUnits: ClosedRange<Int> = 6...20
    /// The units a spacer takes, 1 to 12, which is 16 to 258 points.
    static let spacerUnits: ClosedRange<Int> = 1...12
    /// The narrowest an item may be snapped: one unit, the plain spacer of 16 points.
    static let minimumUnits = 1
    /// The widest an item may be snapped: 1000 units, 21994 points. No kind offers this many, so it only
    /// caps a width no grid width can answer.
    static let maximumUnits = 1000

    /// The units a kind may take, the range a resize drag moves the item between.
    /// For example, a button takes 2 to 10 units, a slider 6 to 20 and a spacer 1 to 12.
    public static func unitRange(for kind: ItemKind) -> ClosedRange<Int> {
        switch kind {
        case .button, .toggle:
            return controlUnits
        case .slider:
            return sliderUnits
        case .spacer:
            return spacerUnits
        }
    }

    /// The whole grid units nearest to `points`, halves rounded away from zero: the one rounding rule of the grid.
    /// It does not clamp, and it does not guard against a number that is not a number; each caller decides both.
    /// For example, 22 points are 1 unit, 33 points are 2 units and 11 points are 1 unit.
    static func gridUnits(for points: CGFloat) -> CGFloat {
        (points / gridUnit).rounded()
    }

    /// The units whose width is nearest `width`, never below `minimumUnits` and never above `maximumUnits`.
    /// For example, 40 points snaps to 2 units and 214 points to 10. A width that is not a number, or a
    /// negative one, answers 1 unit. A positive infinite or huge width answers `maximumUnits`. None of them
    /// traps on the conversion.
    public static func units(forWidth width: CGFloat) -> Int {
        guard !width.isNaN else {
            return minimumUnits
        }
        let nearest = gridUnits(for: width + BarMargins.gap)
        let capped = min(max(nearest, CGFloat(minimumUnits)), CGFloat(maximumUnits))
        return Int(capped)
    }

    /// The width a resize to `units` gives, clamped into the kind's `unitRange(for:)`.
    /// For example, a button asked for 14 units from `.fixed(300)` answers `.fixed(214)`, and a slider with a
    /// 200 point minimum asked for 6 units answers `.flexible(minimum: 126, preferred: 126)`.
    public static func width(for kind: ItemKind, units: Int, current: ItemWidth) -> ItemWidth {
        let allowed = unitRange(for: kind)
        let clamped = min(max(units, allowed.lowerBound), allowed.upperBound)
        let width = Self.width(units: clamped)
        guard case .slider = kind else {
            return .fixed(width)
        }
        let minimum = min(currentMinimum(of: current) ?? ItemDefaults.sliderMinimum, width)
        return .flexible(minimum: minimum, preferred: width)
    }

    /// The minimum the item holds now, or nil for a fixed width, which has no minimum of its own.
    /// `ItemWidth.minimum` answers the width itself for a fixed width, so only the case tells the two apart.
    private static func currentMinimum(of current: ItemWidth) -> CGFloat? {
        if case .flexible(let minimum, _) = current {
            return minimum
        }
        return nil
    }
}
