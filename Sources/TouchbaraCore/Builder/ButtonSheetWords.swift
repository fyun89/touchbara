import CoreGraphics

/// The words of the button sheet, of the Edit... button, of its menu entries and of the delete alert. They
/// live in one place, so the sheet and the menus read the same text, and each phrase is written once.
public enum ButtonSheetWords {
    /// The title of the sheet for a new button.
    public static let newTitle = "New Button"
    /// The title of the sheet for an edit.
    public static let editTitle = "Edit Button"
    /// The title of the New Button... push button of the Hidden row.
    public static let newButtonTitle = "New Button…"
    /// The title of the Edit... push button beside New Button....
    public static let editButtonTitle = "Edit…"
    /// The title of the right-click entry that opens the edit sheet.
    public static let editMenuTitle = "Edit Button…"
    /// The title of the Delete Button... push button and of its right-click entry.
    public static let deleteButtonTitle = "Delete Button…"
    /// The accessible name of the Delete Button... push button.
    public static let deleteButtonName = "Delete Button"
    /// The tooltip of New Button....
    public static let newButtonTooltip = "Make a button that opens an app or website or sends a shortcut"
    /// The visible label of the Type row.
    public static let typeLabel = "Type"
    /// The visible label of the App row.
    public static let appLabel = "App"
    /// The title of the Choose... button of the App row.
    public static let chooseAppTitle = "Choose…"
    /// The accessible name of the Choose... button of the App row.
    public static let chooseAppName = "Choose App"
    /// The text of the App field while no app is chosen.
    public static let noAppChosen = "No app chosen"
    /// The visible label of the Address row.
    public static let addressLabel = "Address"
    /// The accessible name of the Address field.
    public static let webAddressName = "Web address"
    /// The placeholder of the Address field.
    public static let addressPlaceholder = "example.com"
    /// The visible label of the Shortcut row.
    public static let shortcutLabel = "Shortcut"
    /// The text of an empty recorder field.
    public static let clickToRecord = "Click to record"
    /// The text of a recorder field that is recording.
    public static let pressTheKeys = "Press the keys…"
    /// The first caption under the recorder field.
    public static let shortcutCaption = "Click the field, then press the keys."
    /// The second caption under the recorder field.
    public static let keysGoToFrontApp = "The keys go to the app in front."
    /// The accessible name of the clear button inside the recorder field.
    public static let clearShortcutName = "Clear shortcut"
    /// The visible label of the Title row, and its accessible name.
    public static let titleLabel = "Title"
    /// The visible label of the Icon row.
    public static let iconLabel = "Icon"
    /// The visible label of the Preview row.
    public static let previewLabel = "Preview"
    /// The title of the Cancel button, which Esc also presses.
    public static let cancelTitle = "Cancel"
    /// The title of the default button of a new sheet.
    public static let addTitle = "Add"
    /// The title of the default button of an edit sheet.
    public static let okTitle = "OK"
    /// The words before the link of the warning line. The status line reads them with the link in one sentence.
    public static let accessibilityMissing = "Accessibility is missing:"
    /// The link of the warning line, which opens the Accessibility settings.
    public static let openSettingsTitle = "Open Settings"
    /// The title of the destructive button of the delete alert.
    public static let deleteConfirmTitle = "Delete"
    /// The body of the delete alert.
    public static let deleteBody = "It is removed from every group. Revert brings it back until you save."
    /// The note of an edit whose chosen app file is no longer where it was.
    public static let appMovedNote = "This app is not where it was. Choose it again."
    /// The note of an edit whose picture the config names but cannot be read, from `images`.
    /// The button stays.
    public static let pictureMissingNote = "The picture is missing. Choose it again."
    /// The tooltip of Edit... and its entry on a built-in button, which cannot be changed.
    public static let builtInTooltip = "Built-in buttons cannot be changed."
    /// The tooltip of Edit... on a button that only a hand-edited config.json can change.
    public static let configOnlyTooltip = "This button can only be changed in config.json."
    /// The readable name of the icon when there is none.
    public static let noIconName = "No icon"
    /// The readable name of the app's own icon.
    public static let appIconName = "App icon"
    /// The readable name of a picture icon.
    public static let pictureName = "Picture"

    /// The question of the delete alert, with the button's title in curly quotes.
    public static func deleteQuestion(title: String) -> String {
        "Delete the button “\(title)”?"
    }

    /// The tooltip and accessible name of Edit... for the button `title`, in curly quotes.
    public static func editTooltip(title: String) -> String {
        "Edit “\(title)”"
    }

    /// The caption over the buttons of an edit on `groups` groups, or nil for fewer than two groups, since a
    /// button on one group has no copies to name.
    public static func copiesCaption(groups: Int) -> String? {
        guard groups >= 2 else { return nil }
        return "This button is on \(groups) groups. Changes apply to all of them."
    }

    /// The accessible name of the preview strip: its title and its width in whole points.
    public static func previewName(title: String, width: CGFloat) -> String {
        "Preview: \(title), \(Int(width.rounded())) points"
    }

    /// The accessible name of the recorder field: its value, or the word "empty" when no
    /// shortcut is recorded.
    public static func shortcutName(_ text: String?) -> String {
        guard let text, !text.isEmpty else { return "Shortcut, empty" }
        return "Shortcut, \(text)"
    }

    /// The readable name of an icon, for the Icon row's accessible name. A preset symbol reads as its preset name
    /// (`PresetIcons`), and a symbol that is no preset reads as its own name.
    public static func iconName(_ icon: ButtonIcon) -> String {
        switch icon {
        case .noIcon:
            return noIconName
        case .appIcon:
            return appIconName
        case .picture:
            return pictureName
        case .symbol(let symbol):
            return presetName(of: symbol) ?? symbol
        }
    }

    /// The readable name of the preset icon that uses `symbol`, or nil when no preset does.
    private static func presetName(of symbol: String) -> String? {
        PresetIcons.sections(matching: "").flatMap(\.icons).first { $0.symbol == symbol }?.name
    }
}
