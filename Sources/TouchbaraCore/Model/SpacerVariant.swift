import CoreGraphics

/// The three fixed spacers the inventory offers. Each is a whole number of grid units (WidthUnits), so a run of
/// spacers lands on the edit grid. A wide spacer is stored as a plain spacer with a width key, not as a new kind.
public enum SpacerVariant: CaseIterable, Sendable {
    case spacer
    case wide
    case extraWide

    /// The inventory id. Each insert takes the next free "-N" suffix, as spacers do today.
    public var id: String {
        switch self {
        case .spacer:
            return "spacer"
        case .wide:
            return "spacer-wide"
        case .extraWide:
            return "spacer-extra-wide"
        }
    }

    /// The name shown in the inventory, the edit popup and the accessibility labels.
    public var label: String {
        switch self {
        case .spacer:
            return "Spacer"
        case .wide:
            return "Wide Spacer"
        case .extraWide:
            return "Extra Wide Spacer"
        }
    }

    /// The number of grid units: 1, 3 and 6. The width is derived from this table.
    public var units: Int {
        switch self {
        case .spacer:
            return 1
        case .wide:
            return 3
        case .extraWide:
            return 6
        }
    }

    /// The width in points: the grid width of `units`, so 16, 60 and 126.
    public var width: CGFloat {
        WidthUnits.width(units: units)
    }

    /// The name of a spacer that is `width` points wide: the variant's label when the width is exactly one of the
    /// three, otherwise the width in points, for example "Spacer, 40 pt" for a hand-edited width.
    public static func label(forSpacerWidth width: CGFloat) -> String {
        guard let variant = allCases.first(where: { $0.width == width }) else {
            return "Spacer, \(WidthUnits.pointText(width)) pt"
        }
        return variant.label
    }

    /// The wide variant whose width is exactly `width`, or nil for the plain spacer and for any other width.
    /// Only a wide tile draws its name on the tile: the 16 point spacer tile is too narrow for text.
    public static func wideVariant(forSpacerWidth width: CGFloat) -> SpacerVariant? {
        allCases.first(where: { $0 != .spacer && $0.width == width })
    }
}
