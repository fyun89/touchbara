import TouchbaraCore

/// The line the popup shows while a tile dragged over the bar would swap with a button.
/// Pure.
public enum EditSwapNote {
    /// The line for a swap with the button called `name`, or with "this button" when the button has no name.
    ///
    /// - Parameter name: the name the button shows, its title or else its help, nil or empty when it has none.
    /// - Returns: the sentence the popup shows over the swap.
    public static func line(for name: String?) -> String {
        guard let name, !name.isEmpty else {
            return "Release to swap with this button."
        }
        return AppEditWords.swap(with: name)
    }
}
