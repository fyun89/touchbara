/// The words of the icon popover: the search field, the kind row, the colour row and the accessible names of
/// its cells and swatches. They are written here once, so the popover and the tests read one text.
public enum IconPopoverWords {
    /// The placeholder and the accessible name of the search field.
    public static let searchPlaceholder = "Search icons"
    /// The line the popover shows in place of the grid when the search matches no icon.
    public static let noMatches = "No icons match."
    /// The title of the colour row.
    public static let colourTitle = "Colour"
    /// The title of the button that opens the system colour panel.
    public static let customTitle = "Custom…"
    /// The accessible name of a custom colour, and of the custom colour button.
    public static let customName = "Custom colour"
    /// The words a chosen swatch adds to its colour name.
    public static let selectedSuffix = ", selected"
    /// The title of the None entry of the kind row.
    public static let noneTitle = "None"
    /// The title of the App Icon entry of the kind row.
    public static let appIconTitle = "App Icon"
    /// The title of the Picture entry of the kind row.
    public static let pictureTitle = "Picture…"
    /// The accessible name of the Picture entry of the kind row.
    public static let pictureName = "Choose picture"

    /// The title of an entry of the kind row.
    public static func kindTitle(_ kind: IconKindChoice) -> String {
        switch kind {
        case .noIcon:
            return noneTitle
        case .appIcon:
            return appIconTitle
        case .picture:
            return pictureTitle
        }
    }

    /// The accessible name of an entry of the kind row: "No icon", "App icon" or "Choose picture".
    public static func kindName(_ kind: IconKindChoice) -> String {
        switch kind {
        case .noIcon:
            return ButtonSheetWords.noIconName
        case .appIcon:
            return ButtonSheetWords.appIconName
        case .picture:
            return pictureName
        }
    }

    /// The accessible name of a swatch: its colour name, with "selected" added while the row shows it chosen.
    public static func swatchName(_ swatch: Swatch, isChosen: Bool) -> String {
        isChosen ? swatch.name + selectedSuffix : swatch.name
    }

    /// The name of the tile of `symbol`: the readable name of its preset, or the symbol's own name
    /// when no preset holds it.
    public static func tileName(symbol: String) -> String {
        ButtonSheetWords.iconName(.symbol(symbol))
    }
}
