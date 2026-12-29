import Foundation

/// The buttons of one installed app that the command table offers, drawn under the app's heading in the
/// Hidden list.
public struct HiddenAppBlock: Equatable, Sendable {
    /// The short name of the app, as the app names itself, which the heading is made from.
    public let appName: String
    /// The buttons the list draws under the heading, in the order the command table gives them.
    public let rows: [HiddenRow]

    /// The heading the block is drawn under, such as "Herdr Buttons".
    public var heading: String {
        AppCommandWords.heading(app: appName)
    }
}

/// The app blocks of the Hidden list. An installed app gets a block when the command table offers one of
/// its buttons and the key of that button is a command, or when Hidden holds a copy of one of its buttons. A button the
/// list already holds is never offered again, and a button the search does not keep is left out.
public enum HiddenAppRows {
    /// The blocks for `table`, given the apps on this Mac, the ids and buttons the list already holds, the search text,
    /// each row's key answer and the Hidden copies of each button. The blocks sit A to Z by app name, and a block with
    /// no row left is dropped.
    ///
    /// - Parameters:
    ///   - table: the command table. A block keeps the table's order for its rows.
    ///   - installed: the apps on this Mac. A row of an app that is not installed is left out.
    ///   - takenIDs: the ids the list already holds, and the buttons it holds under any id. A button with one of them
    ///     is not offered as a new row.
    ///   - query: the search text. A blank query keeps every row.
    ///   - keyAnswer: what Herdr's keys file says each row's key does. A key that is not a command leaves its row out.
    ///   - held: the Hidden copies of each button, by button id, in the order Hidden keeps them. A copy is drawn under
    ///     the heading as the item it is, so Show places that copy and the button is not offered a second time.
    public static func blocks(
        table: [AppCommandRow], installed: [InstalledAppEntry], takenIDs: Set<String>, query: String,
        keyAnswer: (AppCommandRow) -> HerdrKeyAnswer, held: [String: [HiddenRow]] = [:]
    ) -> [HiddenAppBlock] {
        let installedNames = installedNamesByBundleID(installed)
        let shown = table.filter { row in
            installedNames[row.bundleID] != nil
                && isDrawn(row, takenIDs: takenIDs, held: held, keyAnswer: keyAnswer)
        }
        let byApp = Dictionary(grouping: shown, by: \.bundleID)
        let found = byApp.compactMap { entry in
            block(
                bundleID: entry.key, rows: entry.value, installedName: installedNames[entry.key],
                query: query,
                held: held)
        }
        return found.sorted { $0.appName.localizedStandardCompare($1.appName) == .orderedAscending }
    }

    /// The Hidden copies of app buttons that the app blocks draw as their own rows, by button id, in the order Hidden
    /// keeps them. A copy qualifies when no group holds its button (any group, the shown one included), its app is
    /// installed, and the command table and the presets both name its button. A copy the popup offers that does not
    /// qualify stays an inventory row, which the list draws under Custom. A copy whose button the shown group holds is
    /// not offered (EditInventory.offers), so the list draws it under no heading.
    ///
    /// - Parameters:
    ///   - inventory: the Hidden rows of the inventory, one for each entry of `offers` at its inventory index.
    ///   - offers: the inventory items, in inventory order.
    ///   - onGroups: the items of every group, the shown group included.
    ///   - table: the command table.
    ///   - installed: the apps on this Mac.
    static func heldCopies(
        inventory: [HiddenRow], offers: [BarItem], onGroups: [BarItem], table: [AppCommandRow],
        installed: [InstalledAppEntry]
    ) -> [String: [HiddenRow]] {
        let buttonsOnGroups = Set(onGroups.compactMap(AppCommandPresentation.button(of:)))
        let installedBundleIDs = Set(installed.compactMap(\.bundleID))
        var copies: [String: [HiddenRow]] = [:]
        for row in inventory {
            guard case .inventory(let index) = row.source, offers.indices.contains(index),
                let button = AppCommandPresentation.button(of: offers[index]),
                !buttonsOnGroups.contains(button),
                let tableRow = table.first(where: { $0.buttonID == button }),
                installedBundleIDs.contains(tableRow.bundleID), AppPresets.button(id: button) != nil
            else { continue }
            copies[button, default: []].append(row)
        }
        return copies
    }

    /// True when the block draws `row`. A button with Hidden copies is drawn as those copies. Any other button is drawn
    /// as a new row when the list holds neither its id nor its button, and its key answers that it is a command.
    private static func isDrawn(
        _ row: AppCommandRow, takenIDs: Set<String>, held: [String: [HiddenRow]],
        keyAnswer: (AppCommandRow) -> HerdrKeyAnswer
    ) -> Bool {
        if held[row.buttonID] != nil {
            return true
        }
        return !takenIDs.contains(row.buttonID) && row.isOffered(by: keyAnswer(row))
    }

    /// The name of each installed app by its bundle id. An app without a bundle id has no block.
    private static func installedNamesByBundleID(_ installed: [InstalledAppEntry]) -> [String: String] {
        let pairs = installed.compactMap { app in app.bundleID.map { ($0, app.name) } }
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }

    /// The block of the app `bundleID`: its rows as the list draws them, kept by the search. The heading uses the
    /// preset's short name when there is one, and the installed name otherwise. Nil when no row is left.
    private static func block(
        bundleID: String, rows: [AppCommandRow], installedName: String?, query: String,
        held: [String: [HiddenRow]]
    ) -> HiddenAppBlock? {
        let appName = AppPresets.preset(for: bundleID)?.name ?? installedName ?? bundleID
        let drawn = rows.flatMap { row in
            drawnRows(for: row, appName: appName, held: held[row.buttonID] ?? [])
        }
        let kept = HiddenSearch.matching(drawn, query: query)
        guard !kept.isEmpty else { return nil }
        return HiddenAppBlock(appName: appName, rows: kept)
    }

    /// The rows one button takes in a block: each Hidden copy of it, or else the button's own new row. A button with no
    /// preset takes none, since the preset gives it its words.
    private static func drawnRows(for row: AppCommandRow, appName: String, held: [HiddenRow]) -> [HiddenRow] {
        guard let button = AppPresets.button(id: row.buttonID) else { return [] }
        guard !held.isEmpty else {
            let source = HiddenSource.appCommand(id: button.item.id)
            return [drawnRow(button, appName: appName, id: button.item.id, source: source)]
        }
        return held.map { copy in drawnRow(button, appName: appName, id: copy.id, source: copy.source) }
    }

    /// The row a button of an app block is drawn with: its title, or its help when it has no title, its help in the
    /// app's name, its symbol, and the id and source a Show or a drop acts on.
    private static func drawnRow(
        _ button: AppPresetButton, appName: String, id: String, source: HiddenSource
    ) -> HiddenRow {
        HiddenRow(
            id: id,
            section: .custom,
            title: button.item.title.isEmpty ? button.help : button.item.title,
            detail: AppCommandWords.detail(help: button.help, app: appName),
            symbol: button.item.symbol,
            appPath: nil,
            source: source,
            image: nil,
            appURL: nil,
            spacerWidth: nil)
    }
}
