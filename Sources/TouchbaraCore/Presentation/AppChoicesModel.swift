import Foundation

/// What the app target finds for an app: its display name and the path its icon is drawn from, which is the app bundle.
/// The lookup the list reads answers nil for an app that is not installed, so an installed app is one it answers for.
public struct InstalledApp: Equatable, Sendable {
    /// The app's display name, as Finder shows it, for example "Google Chrome".
    public let name: String
    /// The path the app's icon is drawn from: the app bundle.
    public let iconPath: String

    /// Creates the app from its display name and the path of its icon.
    public init(name: String, iconPath: String) {
        self.name = name
        self.iconPath = iconPath
    }
}

/// One row of the list "Apps with their own choice": an app whose saved choice the bar still acts on, with the words
/// and the items of its row, its pop-up and its remove button. The pop-up selects `choice`, and remove deletes it.
public struct AppChoiceRow: Equatable, Sendable {
    /// The bundle id of the app. The pop-up and the remove button act on this app.
    public let bundleID: String
    /// The name of the app without any mark: its display name when it is installed, else the short name of its preset,
    /// else the bundle id. The list sorts its rows by it.
    public let name: String
    /// True when the lookup found the app, which is when it is installed.
    public let isInstalled: Bool
    /// The words the row shows: `name`, and "<name> (not installed)" for an app that is not installed.
    public let label: String
    /// The path the app's icon is drawn from, or nil for an app that is not installed, which gets the generic icon.
    public let iconPath: String?
    /// The view the pop-up selects: the app's saved choice, which is a group of the file or the app view.
    public let choice: GroupID
    /// The view the app shows with no choice of its own: the app view while take-over is on for an app with a
    /// preset, and the bar's main view otherwise. A pick of it is a removal of the app's choice.
    public let normalView: GroupID
    /// The items of the pop-up: the groups in config order, then the app's own buttons when the app has a preset.
    public let items: [ViewMenuItem]
    /// The tooltip of the remove button: "Use the normal view for <name>".
    public let removeTooltip: String
    /// The accessible name of the pop-up: "View for <name>".
    public let popUpAccessibleName: String
    /// The accessible name of the remove button: "Remove <name>'s choice".
    public let removeAccessibleName: String
}

/// The list "Apps with their own choice" of the Bar block: one row for each saved app choice that the bar still acts
/// on, sorted by name. A saved entry that `MainView.savedChoice` reads as nothing, such as one naming a removed group,
/// is no row, so the list and the bar never disagree about it. Touchbara's own entry is no row either, since the bar
/// never acts on it. The names, icons and installed states come from the lookup the caller passes in, and nothing here
/// reads or writes a file.
public struct AppChoicesModel: Equatable, Sendable {
    /// The heading of the list, which is also the accessible name of the list.
    public static let heading = "Apps with their own view"
    /// The text the list shows in place of its rows when no app has a choice of its own.
    public static let emptyText =
        "No app has its own choice. To give one, pin a view on the bar while that app is in front."

    /// The rows, sorted by name without regard to case, and by bundle id when two names are the same.
    public let rows: [AppChoiceRow]
    /// The ids of the groups of the file. A rebase drops a held pick of a group not in this set.
    /// The app view is no group of the file, so it is not in the set.
    public let groupIDs: Set<GroupID>

    /// Builds the list of `document`.
    ///
    /// - Parameters:
    ///   - document: the config the bar runs with. Its saved app choices, groups, main view and take-over are read.
    ///   - ownBundleID: the bundle id of Touchbara itself, whose saved entry is no row, since the bar never acts on it.
    ///     Nil when it is not known, and then every saved entry is read.
    ///   - installedApp: looks an app up by bundle id: its name and icon path, or nil when it is not installed.
    public init(document: ConfigDocument, ownBundleID: String?, installedApp: (String) -> InstalledApp?) {
        let bundleIDs = document.appMainViews.keys.filter { $0 != ownBundleID }.sorted()
        let found = bundleIDs.compactMap { Self.row(for: $0, in: document, installedApp: installedApp) }
        rows = found.sorted(by: Self.precedes)
        groupIDs = Set(document.groups.map(\.id))
    }

    /// The row of the app `bundleID`, or nil when its saved entry is no choice the bar acts on.
    private static func row(
        for bundleID: String, in document: ConfigDocument, installedApp: (String) -> InstalledApp?
    ) -> AppChoiceRow? {
        let preset = BarViews.appPreset(for: bundleID, in: document)
        guard let choice = MainView.savedChoice(in: document, bundleID: bundleID, app: preset) else {
            return nil
        }
        let installed = installedApp(bundleID)
        let name = installed?.name ?? AppPresets.preset(for: bundleID)?.name ?? bundleID
        let normal = AppChoiceRule.normalView(for: bundleID, in: document)
        return AppChoiceRow(
            bundleID: bundleID,
            name: name,
            isInstalled: installed != nil,
            label: installed == nil ? "\(name) (not installed)" : name,
            iconPath: installed?.iconPath,
            choice: choice,
            normalView: normal,
            items: popUpItems(for: bundleID, in: document, preset: preset, normal: normal),
            removeTooltip: "Use the normal view for \(name)",
            popUpAccessibleName: "View for \(name)",
            removeAccessibleName: "Remove \(name)'s choice")
    }

    /// The items of an app's pop-up: the groups in config order with the normal view marked, a group the app may not
    /// pin greyed with its reason, then the app's own buttons when the app has a preset.
    private static func popUpItems(
        for bundleID: String, in document: ConfigDocument, preset: AppPreset?, normal: GroupID
    ) -> [ViewMenuItem] {
        var items = ViewMenuItem.groups(document.groups, normal: normal, use: .pin(bundleID: bundleID))
        if let preset {
            items.append(ViewMenuItem.appButtons(of: preset, isNormal: normal == .appView))
        }
        return items
    }

    /// The order of the list: by name without regard to case, in the current locale, and then by bundle id.
    private static func precedes(_ lhs: AppChoiceRow, _ rhs: AppChoiceRow) -> Bool {
        let order = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
        guard order == .orderedSame else {
            return order == .orderedAscending
        }
        return lhs.bundleID < rhs.bundleID
    }
}

/// How the list "Apps with their own choice" changes from the rows it shows to the rows its model holds now, by bundle
/// id. Rows that only go are removed with an animation, so a remove or a pick to the normal view fades its row out, and
/// any other change reloads the list. Pure, and it reads no file.
public enum AppChoiceListChange: Equatable, Sendable {
    /// The same rows in the same order: the cells update in place.
    case unchanged
    /// The new rows are the shown ones with the rows at these indexes taken out, and nothing else.
    case removed(IndexSet)
    /// Any other change, such as a row added or the rows reordered: the list reloads.
    case reloaded

    /// The change from the bundle ids the list shows to the bundle ids its model holds.
    ///
    /// - Parameters:
    ///   - shown: the bundle ids of the rows the list shows now, in order.
    ///   - current: the bundle ids of the rows the model holds, in order.
    public static func between(shown: [String], current: [String]) -> AppChoiceListChange {
        if shown == current {
            return .unchanged
        }
        guard isSubsequence(current, of: shown) else {
            return .reloaded
        }
        return .removed(IndexSet(shown.indices.filter { !current.contains(shown[$0]) }))
    }

    /// Whether `small` is `large` with some elements taken out and the rest in the same order.
    private static func isSubsequence(_ small: [String], of large: [String]) -> Bool {
        var position = large.startIndex
        for element in small {
            guard let found = large[position...].firstIndex(of: element) else {
                return false
            }
            position = large.index(after: found)
        }
        return true
    }
}

/// Where the focus goes when a row of the list goes: the row that moves up into its place, or the row before it when it
/// was the last one. Nil when no row is left, and then the focus goes to the control before the list.
public enum AppChoiceListFocus: Sendable {
    /// The row to focus after the row at `removed` goes.
    ///
    /// - Parameters:
    ///   - removed: the index the row had before it went.
    ///   - rowsLeft: how many rows the list holds after the row went.
    public static func row(afterRemoving removed: Int, rowsLeft: Int) -> Int? {
        guard rowsLeft > 0 else {
            return nil
        }
        return min(removed, rowsLeft - 1)
    }

    /// The index that a row has once rows go in one save. A row above it that goes moves it up by one, and a row below
    /// it that goes leaves it where it is. When the row goes too, this is the index of the row that moves up into its
    /// place. When the row was the last one, this can be the number of rows left, which `row(afterRemoving:rowsLeft:)`
    /// turns into the row before it.
    ///
    /// - Parameters:
    ///   - row: the index the row had before any row went.
    ///   - removed: the indexes, before any row went, of the rows that went.
    public static func index(of row: Int, afterRemoving removed: IndexSet) -> Int {
        row - removed.filter { $0 < row }.count
    }
}
