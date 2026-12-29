import Foundation

/// What `ConfigSetAside.run()` did with the config file at its path.
public enum ConfigSetAsideResult: Equatable, Sendable {
    /// The old file is now at `backup`, and the path holds the version 2 defaults.
    case setAside(backup: URL)
    /// The set-aside did not happen. The message is the fixed text with the reason. When the old file could
    /// not be put back, the message says where the old settings are, not that the file was not changed.
    case failed(message: String)
    /// Nothing to set aside: no file, an unreadable file, or a file that is not the old format.
    /// Nothing was touched.
    case notApplicable

    /// The one-time menu note is due after a successful set-aside and lasts until the next save.
    public var showsMenuNote: Bool {
        if case .setAside = self {
            return true
        }
        return false
    }

    /// The result that `run()` reports for an outcome: the same case, with the menu text of a failure.
    init(_ outcome: ConfigSetAsideOutcome) {
        switch outcome {
        case .setAside(let backup):
            self = .setAside(backup: backup)
        case .failed(let failure):
            self = .failed(message: failure.message)
        case .notApplicable:
            self = .notApplicable
        }
    }
}

/// What `ConfigSetAside.attempt()` did with the config file at its path. A failure carries an `OldFileFailure`, so
/// the startup flow can tell an old file that is still at its path from one kept at a backup.
public enum ConfigSetAsideOutcome: Equatable, Sendable {
    /// The old file is now at `backup`, and the path holds the version 2 defaults.
    case setAside(backup: URL)
    /// The set-aside did not happen. The failure says why, and it carries the menu text.
    case failed(OldFileFailure)
    /// Nothing to set aside: no file, an unreadable file, or a file that is not the old format. Nothing was touched.
    case notApplicable
}

/// Sets an old-format (version 1) config file aside. The file the path
/// resolves to is renamed to the lowest free backup name in its own folder. The version 2 defaults are
/// then staged beside it and moved into its place, which refuses to replace a file that another writer
/// created there. A symbolic link is never touched and keeps pointing there.
public struct ConfigSetAside {
    /// The backup names run from config.v1.json.bak to config.v1-99.json.bak.
    private static let lastBackupNumber = 99

    /// The fixed start of the message of a failed set-aside. The reason and an ending follow it.
    private static let failurePrefix = "Could not set the old config file aside: "
    /// The ending when the old file is back at its path, so the file was not changed.
    private static let failureSuffix = ". This run uses the defaults and the file was not changed."

    /// The config path as given. The set-aside works on the file that this path resolves to.
    public let fileURL: URL
    /// Puts the defaults at a URL.
    private let write: (Data, URL) throws -> Void

    /// `write` defaults to `writeAtomically`, so a failed write leaves no partial file at its URL. A
    /// test passes a failing one to reach the restore of the old file.
    public init(
        fileURL: URL,
        write: @escaping (Data, URL) throws -> Void = ConfigSetAside.writeAtomically
    ) {
        self.fileURL = fileURL
        self.write = write
    }

    /// The one default write, shared by ConfigSetAside and ConfigStore. The bytes are written atomically, so a
    /// failed write leaves no partial file at the URL.
    public static func writeAtomically(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
    }

    /// Sets the file aside when it is a plain file in the old format. Any other file, and a missing
    /// one, is left alone. The result carries the menu text of a failure; `attempt()` carries it structured.
    public func run() -> ConfigSetAsideResult {
        ConfigSetAsideResult(attempt())
    }

    /// Sets the file aside like `run()`, and reports a failure with its reason, its menu text and the place of the
    /// old settings when they could not be put back.
    public func attempt() -> ConfigSetAsideOutcome {
        let target = fileURL.resolvingSymlinksInPath()
        let folder = target.deletingLastPathComponent()
        guard Self.holdsOldFormat(at: target) else { return .notApplicable }
        guard let backup = Self.nextFreeBackup(in: folder) else {
            return .failed(Self.failure(Self.allNamesTakenReason))
        }
        do {
            try FileManager.default.moveItem(at: target, to: backup)
        } catch {
            let reason = "\(target.lastPathComponent) could not be renamed to \(backup.lastPathComponent): "
            return .failed(Self.failure(reason + Self.detail(error)))
        }
        // The defaults never go to the config path directly: a write there would replace any file another
        // writer created after the rename. The move refuses an existing target, so that file is kept.
        let staged = folder.appending(path: "config.staged-\(UUID().uuidString).json")
        do {
            try write(ConfigDocument.defaults.encoded(), staged)
            try FileManager.default.moveItem(at: staged, to: target)
        } catch {
            try? FileManager.default.removeItem(at: staged)
            return Self.restore(backup: backup, to: target, after: error)
        }
        return .setAside(backup: backup)
    }

    /// The reason when every backup name is taken, up to config.v1-99.json.bak.
    private static var allNamesTakenReason: String {
        "the backup names \(backupName(1)) to \(backupName(lastBackupNumber)) are all taken"
    }

    /// The backup name for a number: config.v1.json.bak for 1, then config.v1-N.json.bak for 2 to 99.
    private static func backupName(_ number: Int) -> String {
        number == 1 ? "config.v1.json.bak" : "config.v1-\(number).json.bak"
    }

    /// The lowest backup name in `folder` with nothing at it, or nil when every name is taken.
    private static func nextFreeBackup(in folder: URL) -> URL? {
        (1...lastBackupNumber)
            .map { folder.appending(path: backupName($0)) }
            .first { !isTaken($0) }
    }

    /// A name is taken by anything at that path: a file, a folder or a link, even a link whose
    /// target is missing.
    private static func isTaken(_ url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil
    }

    /// True when `url` is a plain file that `ConfigParser` reads as the old format. The check reads the bytes only
    /// for a plain file, so a folder or a link is never read or renamed. The store checks the file the same way
    /// before it replaces it.
    static func holdsOldFormat(at url: URL) -> Bool {
        guard isRegularFile(url), let bytes = try? Data(contentsOf: url) else { return false }
        return ConfigParser.parse(bytes) == .oldFormat
    }

    /// The reason for a new file that could not be written: the fixed words, then the system's text for the error.
    static func newFileNotWritten(_ error: Error) -> String {
        "the new file could not be written: " + detail(error)
    }

    /// True for a plain file. The type is read without following a link, so a link is never taken
    /// for the file it points to.
    private static func isRegularFile(_ url: URL) -> Bool {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        return attributes?[.type] as? FileAttributeType == .typeRegular
    }

    /// Puts the old file back after the new file could not be written or moved into place. The rename
    /// keeps the bytes, so the file comes back byte for byte and no backup is left. If the rename back fails
    /// too, the failure says where the old file is.
    private static func restore(backup: URL, to target: URL, after cause: Error) -> ConfigSetAsideOutcome {
        let reason = newFileNotWritten(cause)
        do {
            try FileManager.default.moveItem(at: backup, to: target)
        } catch {
            let putBack = ", and the old file could not be put back from \(backup.lastPathComponent): "
            let kept = reason + putBack + detail(error)
            let message = failurePrefix + kept + oldSettingsEnding(backupNamed: backup.lastPathComponent)
            return .failed(OldFileFailure(reason: kept, message: message, oldSettingsAt: backup))
        }
        return .failed(failure(reason))
    }

    /// The failure with the fixed message: the fixed start, the reason and the default ending. The old file
    /// is at its path, and the ending says that it was not changed.
    private static func failure(_ reason: String) -> OldFileFailure {
        OldFileFailure(reason: reason, message: failurePrefix + reason + failureSuffix, oldSettingsAt: nil)
    }

    /// The ending when the old file could not be put back. It names the backup where the old settings are,
    /// and it does not say the file was not changed.
    private static func oldSettingsEnding(backupNamed name: String) -> String {
        ". Your old settings are in \(name). This run uses the defaults."
    }

    /// The system's text for an error, without its full stop, so that it can sit before the fixed
    /// end of the message.
    private static func detail(_ error: Error) -> String {
        error.localizedDescription.trimmingCharacters(in: CharacterSet(charactersIn: "."))
    }
}
