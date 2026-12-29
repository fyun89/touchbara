import Foundation

/// The outcome of loading the config file.
public enum ConfigLoadResult: Equatable, Sendable {
    /// The file was read and is valid.
    case loaded(ConfigDocument)
    /// The file was read and is usable, with warnings. Its bad values take their defaults for this
    /// run, and its kept keys are written back on a save.
    case loadedWithWarnings(ParsedConfig)
    /// The file did not exist, so the defaults were written to it.
    case createdDefault(ConfigDocument)
    /// An old-format file is at the path. Nothing was touched: the startup flow asks the user, then sets the file
    /// aside or replaces it.
    case oldFileFound
    /// The file could not be used. It is left as it was, the defaults are used, and `message` says why.
    case invalid(ConfigDocument, message: String)
}

/// A load result with the notice for it. `issue` is the notice to raise once, which carries only the
/// file name and the plain reason. It is nil when the file is used, and for the old format, which the launch
/// flow asks about.
public struct ConfigLoadReport: Equatable, Sendable {
    /// What the app acts on.
    public let result: ConfigLoadResult
    /// The notice for a file that is not used, or for a save that failed. Nil when there is nothing to raise.
    public let issue: ConfigIssue?
}
