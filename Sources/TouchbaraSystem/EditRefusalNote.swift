import TouchbaraCore

/// The short note the edit popup shows when the bar refuses an insert or a move. Pure. Every refusal has a note, so a
/// refused move always says why it did not happen.
public enum EditRefusalNote {
    /// The note for a change the bar cannot take because it is full. It says how to make room.
    public static let fullBar = "The bar is full. Remove an item to make room."

    /// The note for `reason`.
    public static func text(for reason: EditRefusal) -> String {
        switch reason {
        case .barFull:
            fullBar
        case .unknownItem:
            "That item is no longer on the bar."
        case .invalidIndex:
            "That place is not on the bar."
        case .unknownGroup:
            "That group is no longer in the config."
        case .appCommandAlreadyPlaced:
            "That button is already on this group."
        case .appTabLocked:
            AppEditWords.locked(appName: "this app")
        }
    }
}
