/// The entries of the kind row of the icon popover, in the order it shows them. App Icon is offered for
/// Open App only.
public enum IconKindChoice: CaseIterable, Equatable, Sendable {
    /// No icon: the button shows its title alone.
    case noIcon
    /// The app's own icon, which Open App shows.
    case appIcon
    /// A picture the user chooses from a file.
    case picture
}

/// The colour the colour row shows as chosen: one of the swatches, or a colour that none of them holds,
/// which the row names as a custom colour.
public enum ColourSelection: Equatable, Sendable {
    /// One of the swatches of `Swatches.all`: `Swatches.defaultSwatch` while no colour is set.
    case swatch(Swatch)
    /// A colour that no swatch holds.
    case custom(HexColor)
}

/// The answers of the icon popover that are not the grid: the kind row, the colour row and its note. Pure, so
/// the popover asks here and works nothing out itself.
public enum IconPopoverRules {
    /// The kind row for `type`, in order: None, then App Icon for Open App only, then Picture.
    public static func kinds(for type: ButtonType) -> [IconKindChoice] {
        type == .openApp ? [.noIcon, .appIcon, .picture] : [.noIcon, .picture]
    }

    /// The entry of the kind row that `icon` chooses: None for no icon, App Icon for the app's icon and Picture for a
    /// picture. A symbol chooses no entry, since a preset symbol is chosen in the grid.
    public static func chosenKind(for icon: ButtonIcon) -> IconKindChoice? {
        switch icon {
        case .noIcon:
            return .noIcon
        case .appIcon:
            return .appIcon
        case .picture:
            return .picture
        case .symbol:
            return nil
        }
    }

    /// True when the colour row is enabled: for no icon and for a symbol. An app icon and a picture are
    /// drawn in their own colours, so the row is disabled for them.
    public static func colourRowEnabled(for icon: ButtonIcon) -> Bool {
        switch icon {
        case .noIcon, .symbol:
            return true
        case .appIcon, .picture:
            return false
        }
    }

    /// The colour the row shows as chosen for `colour`: White when no colour is set, the swatch of that colour when a
    /// swatch holds it, and a custom colour otherwise.
    public static func colourSelection(for colour: HexColor?) -> ColourSelection {
        guard let colour else { return .swatch(Swatches.defaultSwatch) }
        guard let swatch = Swatches.all.first(where: { $0.color == colour }) else { return .custom(colour) }
        return .swatch(swatch)
    }

    /// The note under the colour row: the hard-to-see note when a colour applies and is under 3 to 1
    /// against the bar, else nil. Every swatch passes, so only a custom colour can show the note.
    public static func colourNote(for colour: HexColor?, icon: ButtonIcon) -> String? {
        guard colourRowEnabled(for: icon) else { return nil }
        return Swatches.note(for: colour ?? Swatches.defaultSwatch.color)
    }
}
