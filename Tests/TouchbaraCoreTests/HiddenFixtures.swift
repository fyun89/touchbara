import Foundation

@testable import TouchbaraCore

/// The fixtures the Hidden list tests share: a list built from a session on the function-keys group at 1200 points,
/// the way the Functions tab builds it, and the app items and installed apps the tests add to a config.
enum HiddenFixtures {
    /// The Hidden list of `config`, the default config when none is given. `installed` are the apps found on the Mac,
    /// `owner` is Touchbara's own bundle id, `missing` holds the paths of apps that are not there, `bundles` maps the
    /// path of an app that an item opens to its bundle id, and `query` is the search text.
    static func list(
        _ config: ConfigDocument = ConfigDocument.defaults,
        installed: [InstalledAppEntry] = [],
        owner: String? = nil,
        missing: Set<String> = [],
        bundles: [String: String] = [:],
        query: String = ""
    ) throws -> HiddenList {
        let session = try EditFixtures.session(config, width: 1200)
        return HiddenList(
            session: session, installed: installed, ownBundleID: owner, missingPaths: missing,
            bundleIDOfApp: { bundles[$0] }, appCommandKeyAnswer: { _ in .shippedDefault }, query: query)
    }

    /// An Open App button titled `title` that opens the app at `path`, 100 points wide.
    static func appItem(_ id: String, title: String, path: String) -> BarItem {
        BarItem(id: id, kind: .button(.openURL(URL(fileURLWithPath: path))), title: title, width: .fixed(100))
    }

    /// An app installed at `path` with the bundle id `bundle`, or with none when `bundle` is nil.
    static func app(_ name: String, at path: String, bundle: String?) -> InstalledAppEntry {
        InstalledAppEntry(name: name, path: path, bundleID: bundle)
    }
}
