import Foundation

/// The SF Symbol names the bar tries for a group's icon, best first. Core picks the names and the app takes
/// the first one the system knows, so a name the system does not know falls back to the default icon.
public enum GroupIcon {
    /// The SF Symbol names to try for a group icon, best first. An empty or blank symbol gives
    /// `[BarGroup.defaultSymbol]`; any other symbol gives that symbol, trimmed of spaces, then the default.
    ///
    /// A symbol that already is the default symbol is given once, so the app never tries the same name
    /// twice.
    public static func candidates(for symbol: String) -> [String] {
        let trimmed = symbol.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed != BarGroup.defaultSymbol else { return [BarGroup.defaultSymbol] }
        return [trimmed, BarGroup.defaultSymbol]
    }
}
