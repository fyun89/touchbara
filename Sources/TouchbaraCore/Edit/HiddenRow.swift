import Foundation

/// Where a Hidden row comes from: an entry of the inventory, by its index there (the index a Hidden drag
/// carries), an app found in an Applications folder, or a command button of an installed app.
public enum HiddenSource: Equatable, Sendable {
    /// The entry at `index` in `EditSession.inventory`.
    case inventory(index: Int)
    /// An app found in an Applications folder and not yet on the bar.
    case installed(InstalledAppEntry)
    /// A command button the command table offers for an installed app, by its button id.
    case appCommand(id: String)
}

/// One row of the Hidden list.
public struct HiddenRow: Equatable, Sendable {
    /// The row's key: the item id of an inventory entry, or the installed row id of an app.
    public let id: String
    /// The heading the row is listed under.
    public let section: HiddenSection
    /// The name the row is drawn with.
    public let title: String
    /// The text under the title: what an app opens, or what an entry is.
    public let detail: String
    /// The SF Symbol the row shows, or nil for a row that shows an app icon or no icon.
    public let symbol: String?
    /// The path of the app the row stands for, for its tooltip and icon, or nil for a row that is no app.
    public let appPath: String?
    /// Where the row comes from.
    public let source: HiddenSource
    /// The picture the row draws: the app's own icon for an installed app, the picture of a picture
    /// button, or nil for a row that draws its symbol or nothing.
    public let image: ItemImage?
    /// The app file the row opens when it is an Open App row, or nil for a row that is no app.
    public let appURL: URL?
    /// The width a spacer row is drawn with, as a dashed box, or nil for a row that is no spacer (the same width the
    /// Displayed list gives the entry).
    public let spacerWidth: CGFloat?

    /// The detail of an app row: "Opens <app name>", or "App not found" when the app's path is in `missingPaths`.
    static func appDetail(name: String, path: String, missingPaths: Set<String>) -> String {
        missingPaths.contains(path) ? "App not found" : "Opens \(name)"
    }
}

/// The rows under one heading of the Hidden list, in draw order.
public struct HiddenSectionRows: Equatable, Sendable {
    /// The heading.
    public let section: HiddenSection
    /// The rows under the heading, in draw order.
    public let rows: [HiddenRow]
}
