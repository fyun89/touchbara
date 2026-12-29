/// What `ConfigStore.replaceOldFile()` did with the config file.
public enum ConfigReplaceResult: Equatable, Sendable {
    /// The defaults were written over the old file. No backup is kept.
    case replaced
    /// The file at the path is not an old-format file now, or there is no file. Nothing was changed.
    case notOldFormat
    /// The defaults could not be written, so the old file is unchanged. The failure says why.
    case failed(OldFileFailure)
}
