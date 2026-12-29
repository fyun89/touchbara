import Foundation

/// Loads and saves the config file at a location the caller chooses.
public struct ConfigStore {
    public let fileURL: URL
    /// Puts the defaults at a URL when a set-aside or a replace writes them. A test passes a failing one to reach
    /// the restore.
    private let write: (Data, URL) throws -> Void

    /// `write` defaults to `ConfigSetAside.writeAtomically`, the one default write, so a failed write leaves no
    /// partial file at its URL.
    public init(
        fileURL: URL,
        write: @escaping (Data, URL) throws -> Void = ConfigSetAside.writeAtomically
    ) {
        self.fileURL = fileURL
        self.write = write
    }

    /// Loads the config. A missing file gets the defaults written to it. An old-format file is reported as
    /// `.oldFileFound`, and nothing is touched: the startup flow asks the user, then calls `setAside()` or
    /// `replaceOldFile()`. An invalid file is never overwritten: the defaults are used and the message says why.
    public func load() -> ConfigLoadResult {
        report().result
    }

    /// The same load as `load()`, with the notice for a file that is not used or a default that could not be
    /// written. The app raises that notice once.
    public func report() -> ConfigLoadReport {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return createDefaultFile()
        }
        return readFile()
    }

    /// Sets the old-format file aside once the user has been told: it is renamed to the lowest free backup
    /// name, and the defaults take its place. See `ConfigSetAside.attempt()`.
    public func setAside() -> ConfigSetAsideOutcome {
        ConfigSetAside(fileURL: fileURL, write: write).attempt()
    }

    /// Writes the defaults over the old-format file after the user confirms Replace, and keeps no backup. The
    /// check is made again on the file the path resolves to, so a file that changed while the question was open is
    /// never replaced, and a symbolic link keeps pointing where it points. The write is atomic, so a failed write
    /// leaves the old bytes. A change by another process between the check and the write is not detected; the
    /// set-aside has the same gap.
    public func replaceOldFile() -> ConfigReplaceResult {
        let target = fileURL.resolvingSymlinksInPath()
        guard ConfigSetAside.holdsOldFormat(at: target) else { return .notOldFormat }
        do {
            try write(ConfigDocument.defaults.encoded(), target)
            return .replaced
        } catch {
            let reason = ConfigSetAside.newFileNotWritten(error)
            let message =
                "Could not replace the old config file: " + reason
                + ". This run uses the defaults and the file was not changed."
            return .failed(OldFileFailure(reason: reason, message: message, oldSettingsAt: nil))
        }
    }

    /// Writes `document` as readable JSON, creating the folders above the file when needed. The bytes come only from
    /// ConfigDocument.encoded(), the one writer.
    public func save(_ document: ConfigDocument) throws {
        let data = try document.encoded()
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }

    /// Reads the file as it is now. An old-format file is reported and left alone.
    private func readFile() -> ConfigLoadReport {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            return unusable(CodingHelpers.message(for: error))
        }
        switch ConfigParser.parse(data) {
        case .document(let document):
            return withoutNotice(.loaded(document))
        case .warned(let parsed):
            return withoutNotice(.loadedWithWarnings(parsed))
        case .oldFormat:
            return withoutNotice(.oldFileFound)
        case .unusable(let message):
            return unusable(message)
        }
    }

    private func createDefaultFile() -> ConfigLoadReport {
        do {
            try save(ConfigDocument.defaults)
            return withoutNotice(.createdDefault(ConfigDocument.defaults))
        } catch {
            let reason = CodingHelpers.message(for: error)
            let message = "Could not write the default config to \(fileURL.path): "
            return ConfigLoadReport(result: invalid(message + reason), issue: .failedWrite(reason: reason))
        }
    }

    /// A load whose file is used, or is the old format, so there is no notice for it.
    private func withoutNotice(_ result: ConfigLoadResult) -> ConfigLoadReport {
        ConfigLoadReport(result: result, issue: nil)
    }

    /// A file that is not used, with its plain reason in the notice and the reason and path in the message.
    private func unusable(_ reason: String) -> ConfigLoadReport {
        ConfigLoadReport(
            result: invalid("Config file \(fileURL.path) could not be used: \(reason)"),
            issue: ConfigIssue.refusedFile(reason))
    }

    private func invalid(_ message: String) -> ConfigLoadResult {
        .invalid(ConfigDocument.defaults, message: message)
    }
}
