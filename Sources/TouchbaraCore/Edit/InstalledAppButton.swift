import Foundation

/// The Open App button an installed app becomes when the user adds it from the Hidden list.
/// The button opens the app's file and shows the app's own icon, with no symbol. The width is passed
/// in, since the fit rule measures the title.
public enum InstalledAppButton {
    /// The longest title a bar button keeps, in characters.
    public static let titleLimit = 24

    /// The button for `app`: an id that no taken id holds, the title cut to `titleLimit` characters, the app's file as
    /// the action, the app's icon and the width given.
    public static func item(for app: InstalledAppEntry, takenIDs: Set<String>, width: ItemWidth) -> BarItem {
        makeItem(for: app, takenIDs: takenIDs, width: width)
    }

    /// The button for `app` at the width the builder's fit rule gives it, measured from the title and the icon
    /// the button has. Every id in `takenIDs` is kept free.
    public static func item(
        for app: InstalledAppEntry, takenIDs: Set<String>, fitting measure: ButtonWidth
    ) -> BarItem {
        let unsized = makeItem(for: app, takenIDs: takenIDs, width: nil)
        return unsized.copy(explicitWidth: measure.width(for: unsized))
    }

    /// The button for `app` with the width given, or with no width when `width` is nil.
    private static func makeItem(
        for app: InstalledAppEntry, takenIDs: Set<String>, width: ItemWidth?
    ) -> BarItem {
        let title = cutTitle(app.name)
        return BarItem(
            id: ButtonIdentity.freeID(base: ButtonIdentity.baseID(forTitle: title), taken: takenIDs),
            kind: .button(.openURL(URL(fileURLWithPath: app.path))),
            title: title,
            symbol: nil,
            image: .appIcon,
            width: width)
    }

    /// The name cut to `titleLimit` characters, and trimmed again so that the cut never leaves a space at its end.
    private static func cutTitle(_ name: String) -> String {
        let cut = String(name.trimmingCharacters(in: .whitespaces).prefix(titleLimit))
        return cut.trimmingCharacters(in: .whitespaces)
    }
}
