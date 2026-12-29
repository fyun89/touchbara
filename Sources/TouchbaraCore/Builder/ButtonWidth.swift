import CoreGraphics

/// The width a builder button is given: the smallest of 3 to 6 grid units whose width holds the icon
/// and the title side by side, or 6 units when even that is too narrow, where the bar cuts the title.
/// The title measure is injected, so the rule can be tested without a font.
public struct ButtonWidth: Sendable {
    /// The grid units a builder button may take.
    public static let unitRange = 3...6

    private let titleWidth: @Sendable (String) -> CGFloat
    private let iconWidth: CGFloat
    private let gap: CGFloat

    /// `titleWidth` measures a title in points, `iconWidth` is the width of an icon, and `gap` separates the
    /// icon from the title when both are shown.
    public init(titleWidth: @escaping @Sendable (String) -> CGFloat, iconWidth: CGFloat, gap: CGFloat) {
        self.titleWidth = titleWidth
        self.iconWidth = iconWidth
        self.gap = gap
    }

    /// The grid units the item's icon and title need: the smallest count in `unitRange` whose width holds
    /// them.
    public func units(for item: BarItem) -> Int {
        let needed = contentWidth(of: item)
        return Self.unitRange.first { WidthUnits.width(units: $0) >= needed } ?? Self.unitRange.upperBound
    }

    /// The fixed width the builder gives `item`.
    public func width(for item: BarItem) -> ItemWidth {
        .fixed(WidthUnits.width(units: units(for: item)))
    }

    /// True when the item has the width the builder would give it, so a change of its title may refit it.
    public func isBuilderWidth(_ item: BarItem) -> Bool {
        item.explicitWidth == width(for: item)
    }

    /// The width the icon and the title take side by side, in points. An icon and a title are separated by
    /// the gap.
    private func contentWidth(of item: BarItem) -> CGFloat {
        let hasIcon = item.hasIconSource
        let hasTitle = !item.title.isEmpty
        let icon = hasIcon ? iconWidth : 0
        let spacing = hasIcon && hasTitle ? gap : 0
        let title = hasTitle ? titleWidth(item.title) : 0
        return icon + spacing + title
    }
}
