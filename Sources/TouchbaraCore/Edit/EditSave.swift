import Foundation

/// Reads and writes the config file. The save rule takes it as a parameter, so tests run without a disk.
/// `write` should replace the file atomically, so that a failed write never leaves half a file.
public protocol ConfigFileAccess: Sendable {
    /// The bytes of the file at `url`, or nil when there is no file there. Throws when the file cannot be read.
    func read(_ url: URL) throws -> Data?

    /// Replaces the bytes of the file at `url`, creating the file when needed.
    func write(_ data: Data, to url: URL) throws
}

/// Why the draft was written beside the config file instead of over it.
public enum DraftReason: Equatable, Sendable {
    /// The file changed on disk after the session started, or was deleted or created since then.
    case fileChanged
    /// The file could not be backed up or written.
    case writeFailed
    /// The file could not be read, so it could not be checked for changes.
    case readFailed
}

/// What a save did.
public enum EditSaveOutcome: Equatable, Sendable {
    /// The draft equals the config the session started with. Nothing was written.
    case unchanged
    /// The draft replaced the file. The old file, if there was one, was copied to `config.json.bak` first, replacing
    /// the one backup from an earlier save.
    case written
    /// The draft went to `draft`, the first free name beside the config file (`config.draft.json`, then
    /// `config.draft-2.json` and so on). The config file was left as it was.
    case draftWritten(DraftReason, draft: URL)
    /// Nothing could be written. `message` names the file and says why.
    case failed(message: String)
}

/// The save rule: write the draft over the file when the file is unchanged, otherwise write the draft beside it,
/// and write nothing when the draft equals the loaded config.
public enum EditSave {
    /// Saves `draft`. `loaded` is the config the session started with. `entryData` holds the bytes of the file as
    /// they were read at that time, or nil when there was no file. The file is replaced only when it still holds
    /// `entryData` and can be read.
    public static func save(
        draft: ConfigDocument, loaded: ConfigDocument, entryData: Data?, fileURL: URL,
        access: any ConfigFileAccess
    ) -> EditSaveOutcome {
        guard draft != loaded else { return .unchanged }
        let name = fileURL.lastPathComponent
        let data: Data
        do {
            data = try draft.encoded()
        } catch let rule as ConfigRuleError {
            return .failed(message: "Could not encode the draft for \(name): \(rule.message).")
        } catch {
            return .failed(message: "Could not encode the draft for \(name): \(error.localizedDescription).")
        }
        let current: Data?
        do {
            current = try access.read(fileURL)
        } catch {
            return writeDraft(data, beside: fileURL, reason: .readFailed, access: access)
        }
        guard current == entryData else {
            return writeDraft(data, beside: fileURL, reason: .fileChanged, access: access)
        }
        do {
            if let current {
                try access.write(current, to: fileURL.appendingPathExtension("bak"))
            }
            try access.write(data, to: fileURL)
        } catch {
            return writeDraft(data, beside: fileURL, reason: .writeFailed, access: access)
        }
        return .written
    }

    /// How many draft names a save tries beside the config file: config.draft.json, then config.draft-2.json up to
    /// config.draft-99.json. When all of them are taken, the save fails and writes nothing.
    private static let draftNameLimit = 99

    /// Writes the draft beside the config file under the first free draft name. The save fails only when no name
    /// is free or this write fails too.
    private static func writeDraft(
        _ data: Data, beside fileURL: URL, reason: DraftReason, access: any ConfigFileAccess
    ) -> EditSaveOutcome {
        let name = fileURL.lastPathComponent
        let failure = EditSaveOutcome.failed(
            message: "Could not save \(name), and the draft could not be written beside it.")
        guard let draftURL = freeDraftURL(beside: fileURL, access: access) else { return failure }
        do {
            try access.write(data, to: draftURL)
            return .draftWritten(reason, draft: draftURL)
        } catch {
            return failure
        }
    }

    /// The first draft name beside the config file that is known to be free, or nil when none within the limit is.
    private static func freeDraftURL(beside fileURL: URL, access: any ConfigFileAccess) -> URL? {
        let base = fileURL.deletingPathExtension().lastPathComponent
        let folder = fileURL.deletingLastPathComponent()
        for number in 1...draftNameLimit {
            let name = number == 1 ? "\(base).draft.json" : "\(base).draft-\(number).json"
            let candidate = folder.appendingPathComponent(name)
            if isFree(candidate, access: access) {
                return candidate
            }
        }
        return nil
    }

    /// True only when the file is known to be absent. A read that throws leaves the name unknown, so it is not free,
    /// and an existing draft is never overwritten.
    private static func isFree(_ url: URL, access: any ConfigFileAccess) -> Bool {
        do {
            return try access.read(url) == nil
        } catch {
            return false
        }
    }
}
