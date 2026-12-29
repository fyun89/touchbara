import Foundation

/// The owner of config.json for the running app: it holds the document the app uses, and it is the one place
/// that writes the file for the settings the app changes by itself (a pin, a Settings row, the return time)
/// and for the Edit Bar save.
///
/// The owner only writes a file that is still what it last read, so a change by another hand stays a change,
/// and it never writes over a value the reader warns about or a key a write would drop. A change it cannot
/// write stays in its document, so a later successful write takes it out with the rest. Every write that
/// reached the file is told to the subscribers, in the order they subscribed, so an open edit session can
/// rebase on it and keep its edit.
///
/// Not Sendable and main thread only, like the rest of the app state.
public final class ConfigOwner {
    /// The document the file holds, plus every change held in memory.
    public private(set) var document: ConfigDocument
    /// Why every implicit update is kept in memory since the start, or nil when updates are written. It is
    /// set at start (blocked, fileUnusable, fileHasWarnings, fileChanged, unreadable) and cleared when an
    /// explicit save writes the file.
    public private(set) var hold: ConfigHoldReason?
    /// The bytes of the file as the owner last saw them, or nil when it never saw one. They are read only
    /// while `hold` is nil, since a held run never writes the file.
    private var baseline: Data?
    /// The document as the file last agreed with the owner: the start document, and every document the owner
    /// has written since. A field that differs from it is a field the owner holds in memory, which a save of
    /// an edit session carries (`carryingHeld`); a field another hand changed is the same in both, so it is
    /// never carried.
    private var synced: ConfigDocument
    /// The config file as the app names it, which may be a symbolic link. The owner resolves it at each read and
    /// write through `locate`, as Edit Bar resolves it at each start, so a link made or moved after launch is
    /// followed.
    private let configURL: URL
    /// Where a path really is now: the target of the symbolic link at config.json, or the path itself.
    private let locate: (URL) -> URL
    /// The file the last save that wrote the file wrote, with the place config.json resolved to when that save
    /// wrote it, or nil before any save wrote the file. While config.json still resolves to that place, the owner
    /// keeps writing the saved file; once it resolves elsewhere, the owner writes where it resolves now.
    private var saved: (file: URL, resolvedFrom: URL)?
    /// The gated file access of the app, which throws `ConfigFileAccessBlocked` once the file is blocked.
    private let access: any ConfigFileAccess
    /// The subscribers, in the order they subscribed. Each is called once after every write that reached
    /// the file.
    private var handlers: [(ConfigWriteEvent) -> Void] = []

    /// The pin an Edit Bar save makes for one app: the group the app returns to. The save sets it through
    /// `AppChoiceRule`, so a pin the rule refuses changes nothing.
    public struct AppPin: Equatable, Sendable {
        /// The bundle id of the app the pin is for.
        public let bundleID: String
        /// The group the app returns to.
        public let view: GroupID

        /// A pin of `view` for the app `bundleID`.
        public init(bundleID: String, view: GroupID) {
            self.bundleID = bundleID
            self.view = view
        }
    }

    /// The reason of a file in the old format, which the owner never writes over.
    private static let oldFormatReason = "The file is in the old format."

    /// The owner of a run that starts at `startup` and reads and writes config.json through `access`, at the
    /// place `locate` gives `configURL` at each read and write. A start whose access is blocked, or a start with
    /// the message of a file that could not be used, keeps every change in memory and reads nothing at all. Any
    /// other start reads the file once and sorts it into the baseline and the hold.
    public init(
        startup: ConfigStartup, configURL: URL, locate: @escaping (URL) -> URL, access: any ConfigFileAccess
    ) {
        self.configURL = configURL
        self.locate = locate
        self.access = access
        document = startup.config
        synced = startup.config
        let start = Self.classify(startup: startup, fileURL: locate(configURL), access: access)
        hold = start.hold
        baseline = start.baseline
    }

    /// Keeps `handler` for the life of the owner. It is called after every write that reached the file,
    /// with the document, the bytes now in the file and the bytes they replaced, so an open edit session
    /// can rebase on the event and save over the file instead of taking the draft beside it.
    public func subscribe(_ handler: @escaping (ConfigWriteEvent) -> Void) {
        handlers.append(handler)
    }

    /// Applies `change` to the document and writes it when the owner may write the file. A change that
    /// breaks a rule, or that holds a value the reader would warn on, is dropped with its plain reason and
    /// leaves the document as it was. Otherwise the change is in the document whatever happens next, and it
    /// is written only while the file is still what the owner last saw and no hold stands on the run.
    @discardableResult
    public func update(_ change: (inout ConfigDocument) -> Void) -> ConfigUpdateOutcome {
        var copy = document
        change(&copy)
        guard copy != document else { return .unchanged }
        switch checked(copy) {
        case .refused(let message):
            return .refused(message: message)
        case .ready(let data):
            document = copy
            if let hold {
                return .heldInMemory(hold)
            }
            return writeIfAllowed(data)
        }
    }

    /// `document` with every change the owner holds in memory put on it, so the fields Edit Bar does not
    /// edit keep their values while the groups and the unused items stay the ones of `document`. A change a
    /// held run keeps in memory is not lost at Done by this, and a change another hand made to the file is
    /// not a held one, so it is never carried back.
    public func carryingHeld(_ document: ConfigDocument) -> ConfigDocument {
        document.carrying(held: self.document, since: synced)
    }

    /// Saves an Edit Bar draft through `EditSave` unchanged, so the byte check, the backup and the draft
    /// beside the file are exactly the ones Edit Bar has today, and a file that loaded with warnings is
    /// still written when the user asks for it. `fileURL` is the file the edit session read, which the
    /// app resolved when it started that session, and it is the file the save writes.
    ///
    /// What the draft writes is the draft with the changes the owner holds in memory on it (`carryingHeld`),
    /// unless the draft equals what the session loaded, since an unedited draft writes nothing and a held
    /// change then stays held. A change the owner holds in memory is not lost at Done: a save that writes
    /// writes the draft's groups and unused items plus the held values of the fields Edit Bar does not edit,
    /// and a save that writes nothing leaves the held change held. The views of a group the draft takes away (one
    /// `loaded` holds and `draft` does not) are dropped from what is written, so a pin held in memory to that group
    /// is not written (`dropViewReferences`).
    ///
    /// `pin` is the app pin the save makes. It is set on the document the save writes, after the held changes
    /// are carried and through `AppChoiceRule`, so a pin the rule refuses, or one to a group the draft does not
    /// hold, changes nothing. A pin that changes the document makes the save write it, with the held changes. A
    /// pin that changes nothing leaves the save as it is without one, so an unchanged draft with no effective pin
    /// writes nothing and holds its changes.
    ///
    /// The owner moves on only when the file was really replaced: it keeps writing the file it wrote while
    /// config.json still resolves where the save found it (`saved`), the document and the sync point become
    /// what was written, the hold is cleared, the baseline becomes the bytes of what was written and every
    /// subscriber is told. Any other outcome leaves the owner as it was.
    public func saveEdit(
        draft: ConfigDocument, loaded: ConfigDocument, entryData: Data?, fileURL: URL, pin: AppPin? = nil
    ) -> EditSaveOutcome {
        let carried = carryingHeld(draft)
        var toSave = draft == loaded ? draft : carried
        if let pin, let pinned = Self.pinning(pin, onto: carried) {
            toSave = pinned
        }
        toSave.dropViewReferences(to: Set(loaded.groups.map(\.id)).subtracting(draft.groups.map(\.id)))
        let outcome = EditSave.save(
            draft: toSave, loaded: loaded, entryData: entryData, fileURL: fileURL, access: access)
        guard outcome == .written, let data = Self.bytes(of: toSave) else { return outcome }
        saved = (file: fileURL, resolvedFrom: locate(configURL))
        document = toSave
        synced = toSave
        hold = nil
        baseline = data
        announce(ConfigWriteEvent(document: toSave, data: data, previousData: entryData))
        return outcome
    }

    /// The document `carried` takes `pin` to, or nil when the pin changes nothing. A group `carried` does not
    /// hold is no pin, and a group the rule refuses for its app, such as a copy of another app, leaves the
    /// document as it is. The pin is set on the carried document, so a held entry of the same app is replaced
    /// and one of another app stays.
    private static func pinning(_ pin: AppPin, onto carried: ConfigDocument) -> ConfigDocument? {
        guard ChoiceRefusal.missingGroup(pin.view, in: carried) == nil else { return nil }
        let operation = AppChoiceRule.operation(for: pin.view, bundleID: pin.bundleID, in: carried)
        var pinned = carried
        operation.apply(to: &pinned, bundleID: pin.bundleID)
        return pinned == carried ? nil : pinned
    }

    /// What the owner takes from its file at the start: the bytes it takes as its own, and the reason it
    /// keeps every change in memory, or nil.
    private struct Start {
        /// The bytes of the file the owner takes as its own, or nil when it has none.
        let baseline: Data?
        /// Why the run keeps every change in memory, or nil when it writes them.
        let hold: ConfigHoldReason?
    }

    /// What `checked` answers for a document: the bytes it writes, or the plain reason the change is dropped.
    private enum CheckedBytes {
        /// The bytes of the document, which a write puts in the file.
        case ready(Data)
        /// The change is dropped, with the plain reason the reader would give.
        case refused(message: String)
    }

    /// Where a start leaves the owner: a blocked access and a file that could not be used hold the whole
    /// run and read nothing, and any other start reads the file once and reads it as the one reader does.
    private static func classify(
        startup: ConfigStartup, fileURL: URL, access: any ConfigFileAccess
    ) -> Start {
        if case .blocked(let message) = startup.access {
            return Start(baseline: nil, hold: .blocked(message: message))
        }
        if let message = startup.message {
            return Start(baseline: nil, hold: .fileUnusable(message: message))
        }
        return readStart(fileURL: fileURL, access: access, config: startup.config)
    }

    /// The start state of a file the launch flow left open. No file is no baseline and no hold, since the
    /// owner creates the file on its first write. A read that fails now holds the run for its reason only.
    private static func readStart(
        fileURL: URL, access: any ConfigFileAccess, config: ConfigDocument
    ) -> Start {
        let current: Data?
        do {
            current = try access.read(fileURL)
        } catch let blocked as ConfigFileAccessBlocked {
            return Start(baseline: nil, hold: .blocked(message: blocked.message))
        } catch {
            return Start(baseline: nil, hold: .unreadable(message: CodingHelpers.message(for: error)))
        }
        guard let current else {
            return Start(baseline: nil, hold: nil)
        }
        return parsedStart(current, config: config)
    }

    /// The start state of the bytes at the config path. A file the reader takes as the start's own config
    /// is the owner's, and any other file is one the owner was not told about, so it is never written over.
    private static func parsedStart(_ bytes: Data, config: ConfigDocument) -> Start {
        switch ConfigParser.parse(bytes) {
        case .document(let parsed) where parsed == config:
            return Start(baseline: bytes, hold: nil)
        case .document:
            return Start(baseline: nil, hold: .fileChanged)
        case .warned(let parsed):
            return warnedStart(parsed, bytes: bytes, config: config)
        case .unusable(let message):
            return Start(baseline: nil, hold: .fileUnusable(message: message))
        case .oldFormat:
            return Start(baseline: nil, hold: .fileUnusable(message: oldFormatReason))
        }
    }

    /// The start state of a file with warnings. Kept keys are written back by the owner, so a file whose
    /// every warning names a kept key is the owner's, and any other file is never written over.
    private static func warnedStart(_ parsed: ParsedConfig, bytes: Data, config: ConfigDocument) -> Start {
        guard parsed.config == config else {
            return Start(baseline: nil, hold: .fileChanged)
        }
        if parsed.warnsOnlyOfKeptKeys {
            return Start(baseline: bytes, hold: nil)
        }
        return Start(baseline: nil, hold: .fileHasWarnings)
    }

    /// The bytes of `document`, or the plain reason the change is dropped. The owner never writes a value
    /// the reader would warn on or drop: `encoded()` refuses a document that breaks a rule with that
    /// reason, and a read back with warnings gives them, unless every warning names a key the write keeps.
    private func checked(_ document: ConfigDocument) -> CheckedBytes {
        let data: Data
        do {
            data = try document.encoded()
        } catch let rule as ConfigRuleError {
            return .refused(message: rule.message)
        } catch {
            return .refused(message: CodingHelpers.message(for: error))
        }
        switch ConfigParser.parse(data) {
        case .document:
            return .ready(data)
        case .warned(let parsed) where parsed.warnsOnlyOfKeptKeys:
            return .ready(data)
        case .warned(let parsed):
            return .refused(message: parsed.warnings.map(\.message).joined(separator: " "))
        case .unusable(let message):
            return .refused(message: message)
        case .oldFormat:
            return .refused(message: "The document was read back as the old format.")
        }
    }

    /// The file an implicit read or write goes to now: the file the last save wrote while config.json still
    /// resolves to the place that save found, and otherwise the place config.json resolves to now, which is how
    /// Edit Bar finds its file at each start.
    private func currentFile() -> URL {
        let here = locate(configURL)
        guard let saved, saved.resolvedFrom == here else { return here }
        return saved.file
    }

    /// Writes `data` over the file when the file is still what the owner last saw, and holds the change
    /// otherwise. It is one write to config.json only: no backup file and no draft beside the file, which
    /// are the Edit Bar save's way. A file another hand changed is never written over, and a file that
    /// became junk is such a change. The read and the write both go to the one file `currentFile` names.
    private func writeIfAllowed(_ data: Data) -> ConfigUpdateOutcome {
        let file = currentFile()
        let current: Data?
        do {
            current = try access.read(file)
        } catch let blocked as ConfigFileAccessBlocked {
            return .heldInMemory(.blocked(message: blocked.message))
        } catch {
            return .heldInMemory(.unreadable(message: CodingHelpers.message(for: error)))
        }
        guard current == baseline else {
            return .heldInMemory(.fileChanged)
        }
        return write(data, to: file)
    }

    /// Writes `data` over `file` and tells every subscriber. A failed write leaves the baseline where it
    /// was, so the next successful write takes the held changes out with it.
    private func write(_ data: Data, to file: URL) -> ConfigUpdateOutcome {
        let previous = baseline
        do {
            try access.write(data, to: file)
        } catch {
            return .heldInMemory(.writeFailed(message: CodingHelpers.message(for: error)))
        }
        baseline = data
        synced = document
        announce(ConfigWriteEvent(document: document, data: data, previousData: previous))
        return .written
    }

    /// The bytes of `document`, or nil when it cannot be encoded. `EditSave` encoded the same draft before
    /// it wrote the file, so this nil is not reached, and the owner keeps what it has rather than stop the
    /// run.
    private static func bytes(of document: ConfigDocument) -> Data? {
        try? document.encoded()
    }

    /// Gives `event` to every subscriber, in the order they subscribed. It is called only once the
    /// document, the hold and the baseline are in their new state, so a subscriber reads what the write
    /// left behind.
    private func announce(_ event: ConfigWriteEvent) {
        for handler in handlers {
            handler(event)
        }
    }
}
