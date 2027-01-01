/// The warning mark that the status menu puts in front of a row which needs the user's attention. Every such row takes
/// its mark from here, so they all show the same sign and the same space.
public enum MenuWarning {
    /// The sign and the space after it. U+FE0E asks for the text form of the sign, so the menu draws it in the text
    /// colour and not as a coloured emoji.
    private static let mark = "\u{26A0}\u{FE0E} "

    /// The title with the warning mark in front of it. The title's own words are not changed.
    public static func marked(_ title: String) -> String {
        mark + title
    }
}
