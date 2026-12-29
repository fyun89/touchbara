/// The lines of the builder's Type pop-up, top to bottom: a kind, or a separator between the groups of kinds. A kind is
/// found by its type, never by its position, so a kind added later keeps the identity of the others.
public enum ButtonTypeMenu {
    /// One line of the pop-up: a kind, or the separator that divides the groups.
    public enum Entry: Equatable, Sendable {
        case kind(ButtonType)
        case separator
    }

    /// The lines in order: Open App and Open Website; then Send Shortcut, Type Text and Run Steps; then Run Script.
    public static let entries: [Entry] = [
        .kind(.openApp), .kind(.openWebsite), .separator,
        .kind(.sendShortcut), .kind(.typeText), .kind(.runSteps), .separator,
        .kind(.runScript)
    ]

    /// The kinds on the menu, in order, without the separators.
    public static let types: [ButtonType] = entries.compactMap { entry in
        if case .kind(let type) = entry {
            return type
        }
        return nil
    }
}
