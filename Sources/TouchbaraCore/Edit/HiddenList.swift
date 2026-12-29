import Foundation

/// The Hidden list of the Functions tab for one group. It holds
/// every entry the bar does not show, under its heading, and the apps on this Mac that no offer and no shown item
/// already opens, filtered by the search text.
public struct HiddenList: Equatable, Sendable {
    /// The headings that have rows, in draw order. A heading with no rows is dropped. Apps is the last of them.
    public let sections: [HiddenSectionRows]
    /// The blocks of the buttons the command table offers for the installed apps, and of the Hidden copies of those
    /// buttons, A to Z by app name. They are drawn after Custom and before Apps, each under its app's heading.
    public let appBlocks: [HiddenAppBlock]

    /// Every row of the list in draw order: the rows under the headings before Apps, then the app blocks, then the
    /// rows under Apps.
    public var rows: [HiddenRow] {
        let beforeApps = sections.filter { $0.section != .apps }.flatMap(\.rows)
        let apps = sections.filter { $0.section == .apps }.flatMap(\.rows)
        return beforeApps + appBlocks.flatMap(\.rows) + apps
    }

    /// True when no row is drawn, so the list shows its no-match row.
    public var showsNoMatch: Bool {
        rows.isEmpty
    }

    /// Builds the list for `session`.
    /// - Parameters:
    ///   - session: the edit session of the group. Its inventory holds the offers and its items the shown group.
    ///   - installed: the apps the scan found, in the order the scan gives them.
    ///   - ownBundleID: Touchbara's own bundle id, which is left out of the installed apps, or nil.
    ///   - missingPaths: the app paths that are not on the disk, for the "App not found" detail.
    ///   - bundleIDOfApp: the bundle id of the app at a path, or nil when it is not known.
    ///   - pathKey: the key a path is matched by, which an offer's app path and an installed app's path both go
    ///     through, so a link and the app it points to are one app. The default keeps each path as it is.
    ///   - appCommandTable: the command table whose offered rows make the app blocks. The default offers none.
    ///   - appCommandKeyAnswer: what Herdr's keys file says each row's key does. A row whose key is not a command is
    ///     left out. It has no default, so every caller answers it: a caller that reads no keys file
    ///     passes `.shippedDefault` for each row.
    ///   - query: the search text. A blank query shows every row.
    public init(
        session: EditSession,
        installed: [InstalledAppEntry],
        ownBundleID: String?,
        missingPaths: Set<String>,
        bundleIDOfApp: (String) -> String?,
        pathKey: (String) -> String = { $0 },
        appCommandTable: [AppCommandRow] = [],
        appCommandKeyAnswer: (AppCommandRow) -> HerdrKeyAnswer,
        query: String
    ) {
        let model = FunctionsListModel(session: session)
        let offers = session.inventory
        let inventory = HiddenRow.inventoryRows(session: session, model: model, missingPaths: missingPaths)
        let onGroups = session.resultingConfig.items(outside: session.layer) + session.items
        let held = HiddenAppRows.heldCopies(
            inventory: inventory, offers: offers, onGroups: onGroups, table: appCommandTable,
            installed: installed)
        let heldRows = held.values.flatMap { $0 }
        let customRows = inventory.filter { !heldRows.contains($0) }
        let covering = HiddenRow.coveringApps(
            session: session, bundleIDOfApp: bundleIDOfApp, pathKey: pathKey)
        let installedRows = HiddenRow.installedRows(
            installed: installed, covering: covering, ownBundleID: ownBundleID,
            takenIDs: Set(inventory.map(\.id)), missingPaths: missingPaths, pathKey: pathKey)
        let matching = HiddenSearch.matching(customRows + installedRows, query: query)
        sections = Self.sections(of: matching)
        let taken = Self.takenIDs(session: session, offers: offers, inventory: inventory)
        appBlocks = HiddenAppRows.blocks(
            table: appCommandTable, installed: installed, takenIDs: taken, query: query,
            keyAnswer: appCommandKeyAnswer, held: held)
    }

    /// The ids the list draws, and the buttons it holds under any id: the ids of the inventory rows and of the shown
    /// group's items, and the app buttons of the inventory and of the shown group. An app button is offered as a new
    /// row only when none of these holds it, so a button a group or Hidden already holds is never offered again.
    private static func takenIDs(
        session: EditSession, offers: [BarItem], inventory: [HiddenRow]
    ) -> Set<String> {
        let buttons = (offers + session.items).compactMap(AppCommandPresentation.button(of:))
        return Set(inventory.map(\.id) + session.items.map(\.id) + buttons)
    }

    /// The rows grouped under their headings in draw order: Spacers, Keyboard, Custom and Apps. Apps is sorted by
    /// title, and the other headings keep the order their rows came in.
    private static func sections(of rows: [HiddenRow]) -> [HiddenSectionRows] {
        HiddenSection.allCases.compactMap { section in
            let inSection = rows.filter { $0.section == section }
            guard !inSection.isEmpty else { return nil }
            let ordered = section == .apps ? byTitle(inSection) : inSection
            return HiddenSectionRows(section: section, rows: ordered)
        }
    }

    /// The rows sorted A to Z by title, with localized standard compare, so case and accents do not count, and by id
    /// when two titles are the same.
    private static func byTitle(_ rows: [HiddenRow]) -> [HiddenRow] {
        rows.sorted { lhs, rhs in
            let order = lhs.title.localizedStandardCompare(rhs.title)
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
    }
}
