import Foundation

extension HiddenRow {
    /// The Apps rows of the installed apps. Each app is listed once, in the
    /// order the scan gave, unless an offer or a shown item already opens it. Touchbara itself is left out, and an
    /// installed row never takes the id of a row the list already draws.
    static func installedRows(
        installed: [InstalledAppEntry], covering: [CoveringApp], ownBundleID: String?,
        takenIDs: Set<String>, missingPaths: Set<String>, pathKey: (String) -> String
    ) -> [HiddenRow] {
        var listedKeys = Set<String>()
        var rows: [HiddenRow] = []
        for app in installed where !isOwn(app, ownBundleID) && !isCovered(app, covering, pathKey: pathKey) {
            guard listedKeys.insert(key(of: app, pathKey: pathKey)).inserted else { continue }
            let row = installedRow(app, missingPaths: missingPaths)
            if !takenIDs.contains(row.id) {
                rows.append(row)
            }
        }
        return rows
    }

    /// True when `app` is Touchbara itself, whose bundle id is left out.
    private static func isOwn(_ app: InstalledAppEntry, _ ownBundleID: String?) -> Bool {
        guard let ownBundleID else { return false }
        return app.bundleID == ownBundleID
    }

    /// True when an offer or a shown item opens `app`: the same bundle id when both are known, else the same path under
    /// `pathKey`, the key the covering apps already went through.
    private static func isCovered(
        _ app: InstalledAppEntry, _ covering: [CoveringApp], pathKey: (String) -> String
    ) -> Bool {
        covering.contains { cover in
            if let coverID = cover.bundleID, let appID = app.bundleID {
                return coverID == appID
            }
            return cover.path == pathKey(app.path)
        }
    }

    /// The key an app is listed once under: its bundle id, or its path under `pathKey` when it has none.
    private static func key(of app: InstalledAppEntry, pathKey: (String) -> String) -> String {
        if let bundleID = app.bundleID {
            return "bundle:" + bundleID
        }
        return "path:" + pathKey(app.path)
    }

    /// The Apps row of an installed app. It draws the app's own icon, so it has no symbol and carries the app file
    /// the bar button will open.
    private static func installedRow(_ app: InstalledAppEntry, missingPaths: Set<String>) -> HiddenRow {
        HiddenRow(
            id: app.rowID,
            section: .apps,
            title: app.name,
            detail: appDetail(name: app.name, path: app.path, missingPaths: missingPaths),
            symbol: nil,
            appPath: app.path,
            source: .installed(app),
            image: .appIcon,
            appURL: URL(fileURLWithPath: app.path),
            spacerWidth: nil)
    }
}
