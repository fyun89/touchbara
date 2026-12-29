import Foundation

/// Why an old-format config file could not be set aside or replaced, with the menu text that says so.
public struct OldFileFailure: Equatable, Sendable {
    /// The reason in words, such as "the new file could not be written: ...". The menu text puts it after a fixed
    /// start.
    public let reason: String
    /// The menu text: the fixed start, the reason, and an ending that says whether the old file was changed.
    public let message: String
    /// Where the old settings are, when they could not be put back at the config path. Nil when the old file is still
    /// at its path and was not changed.
    public let oldSettingsAt: URL?

    /// Creates a failure from its reason, its menu text and where the old settings are, if they moved.
    public init(reason: String, message: String, oldSettingsAt: URL?) {
        self.reason = reason
        self.message = message
        self.oldSettingsAt = oldSettingsAt
    }
}
