/// A choice the icon popover reports to the button draft: an icon, or a colour from the colour row.
public enum IconPick: Equatable, Sendable {
    /// An icon: None, a preset symbol, App Icon, or a picture the builder has named.
    case icon(ButtonIcon)
    /// A colour of the colour row: a swatch, or a custom colour.
    case colour(HexColor)
}

extension ButtonDraft {
    /// Applies a pick of the icon popover to the draft and reports whether the draft took it. An icon is set
    /// as `setIcon` sets it, so App Icon on a kind other than Open App is not a pick. A colour is set only
    /// while the colour row is enabled, which is for no icon and for a symbol. For an app icon or a picture
    /// a colour changes nothing and the pick reports false.
    @discardableResult
    public mutating func apply(_ pick: IconPick) -> Bool {
        switch pick {
        case .icon(let chosen):
            setIcon(chosen)
            return true
        case .colour(let colour):
            guard IconPopoverRules.colourRowEnabled(for: icon) else { return false }
            setSymbolColor(colour)
            return true
        }
    }
}
