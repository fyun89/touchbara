/// An app found in an Applications folder. Its name is its file name without ".app", its path is the
/// resolved path of the bundle, and its bundle id is nil when the Info.plist has none or cannot be read.
public struct InstalledAppEntry: Equatable, Sendable {
    /// The prefix of the row id of every installed app, so an installed row never takes the id of an item.
    public static let rowIDPrefix = "installed:"

    /// The name the app is shown under, without ".app".
    public let name: String
    /// The resolved path of the app bundle.
    public let path: String
    /// The bundle id from the Info.plist, or nil when there is none.
    public let bundleID: String?

    public init(name: String, path: String, bundleID: String?) {
        self.name = name
        self.path = path
        self.bundleID = bundleID
    }

    /// The id of the Hidden row the app is drawn as: the prefix and the bundle id, or the path when there is no bundle
    /// id. The id never reaches config.json.
    public var rowID: String {
        Self.rowIDPrefix + (bundleID ?? path)
    }
}
