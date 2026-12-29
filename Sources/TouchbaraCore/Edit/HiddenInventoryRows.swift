import Foundation

extension HiddenRow {
    /// An app that an offer or a shown item already opens: its bundle id when it is known, and its path.
    struct CoveringApp: Equatable {
        let bundleID: String?
        let path: String
    }

    /// The rows of the inventory, one per entry in inventory order, each under the heading its kind gives it. An
    /// app row says what it opens, or that the app is missing.
    static func inventoryRows(
        session: EditSession, model: FunctionsListModel, missingPaths: Set<String>
    ) -> [HiddenRow] {
        zip(model.hidden, session.inventory).enumerated().map { index, pair in
            inventoryRow(index: index, function: pair.0, item: pair.1, missingPaths: missingPaths)
        }
    }

    /// The apps the offers and the shown group open, each with its bundle id and its path under `pathKey`, for the
    /// installed merge. The path is the key an installed app is matched by, so a link an offer opens matches it.
    static func coveringApps(
        session: EditSession, bundleIDOfApp: (String) -> String?, pathKey: (String) -> String
    ) -> [CoveringApp] {
        (session.inventory + session.items).compactMap { HiddenSection.appURL(of: $0) }.map { url in
            CoveringApp(bundleID: bundleIDOfApp(url.path), path: pathKey(url.path))
        }
    }

    /// The row of the inventory entry `item` at `index`. It is shown the way its Hidden function row says, except that
    /// an app row says what it opens.
    private static func inventoryRow(
        index: Int, function: FunctionsRow, item: BarItem, missingPaths: Set<String>
    ) -> HiddenRow {
        let app = HiddenSection.appURL(of: item)
        let detail = app.map { url in
            appDetail(
                name: AppBundleName.plainName(ofFileName: url.lastPathComponent), path: url.path,
                missingPaths: missingPaths)
        }
        return HiddenRow(
            id: function.id,
            section: HiddenSection.of(item),
            title: function.title,
            detail: detail ?? function.detail,
            symbol: function.symbol,
            appPath: app?.path,
            source: .inventory(index: index),
            image: item.image,
            appURL: app,
            spacerWidth: function.spacerWidth)
    }
}
