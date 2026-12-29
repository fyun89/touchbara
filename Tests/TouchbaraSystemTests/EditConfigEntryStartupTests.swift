import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Edit mode and the launch gate on config.json. A blocked file gives an invalid entry, a blocked save
/// neither reads nor writes the file, and the old-format message says that Touchbara asks at launch.
@Suite("Edit mode and the launch gate on config.json")
struct EditConfigEntryStartupTests {
    static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")
    static let oldFormatBytes = Data(#"{"barHeight":40,"functionKeys":[],"controls":[]}"#.utf8)
    static let draft = ConfigDocument(barHeight: 33, groups: PrebuiltGroups.all)
    static let blockedText =
        "Could not set the old config file aside: test. This run uses the defaults and the file was not changed."
    static let saveFailure = EditSaveOutcome.failed(
        message: "Could not save config.json, and the draft could not be written beside it.")

    /// Edit mode's save of `draft` through `access`, against a config that is not the draft.
    static func save(through access: any ConfigFileAccess) -> EditSaveOutcome {
        EditSave.save(
            draft: draft, loaded: ConfigDocument.defaults, entryData: nil, fileURL: file, access: access)
    }

    /// Checks that edit mode gets no access after a blocked start: its entry is invalid with the start's message, its
    /// save fails, and the store sees no read and no write.
    static func expectNoAccess(after startup: ConfigStartup, at url: URL) throws {
        let message = try #require(startup.message)
        let files = CountingFiles(files: [url: oldFormatBytes])
        let gate = GatedConfigFiles(base: files, state: startup.access)
        #expect(EditConfigEntry.read(fileURL: url, access: gate) == .invalid(message: message))
        #expect(save(through: gate) == saveFailure)
        #expect(files.reads == 0)
        #expect(files.writes == 0)
    }

    /// Input: a blocked gate with a stored message, over a store that holds a valid file. Expected: the entry
    /// is invalid with that message, and the store is never read. Why: the menu shows the reason and Edit Bar
    /// does not start.
    @Test("a blocked gate makes the entry invalid with the stored message, and the store is never read")
    func blockedGateGivesInvalidEntry() throws {
        let data = try ConfigDocument.defaults.encoded()
        let files = CountingFiles(files: [Self.file: data])
        let gate = GatedConfigFiles(base: files, state: .blocked(message: Self.blockedText))
        #expect(EditConfigEntry.read(fileURL: Self.file, access: gate) == .invalid(message: Self.blockedText))
        #expect(files.reads == 0)
    }

    /// Input: an open gate over a store that holds a valid file. Expected: the entry loads with the file's bytes, and
    /// the store is read once. Why: after a normal start the file is read as it is.
    @Test("an open gate lets edit mode read the file through")
    func openGateReadsThrough() throws {
        let data = try ConfigDocument.defaults.encoded()
        let files = CountingFiles(files: [Self.file: data])
        let gate = GatedConfigFiles(base: files, state: .open)
        let entry = EditConfigEntry.read(fileURL: Self.file, access: gate)
        #expect(entry == .loaded(ConfigDocument.defaults, entryData: data))
        #expect(files.reads == 1)
    }

    /// Input: a blocked gate, and a save of a draft that differs from the loaded config. Expected: the save fails, and
    /// the store is neither read nor written. Why: a save after a blocked start cannot create or replace
    /// config.json.
    @Test("a blocked gate stops a save before it reads or writes the file")
    func blockedGateStopsSave() {
        let files = CountingFiles(files: [Self.file: Self.oldFormatBytes])
        let gate = GatedConfigFiles(base: files, state: .blocked(message: Self.blockedText))
        #expect(Self.save(through: gate) == Self.saveFailure)
        #expect(files.reads == 0)
        #expect(files.writes == 0)
    }

    /// Input: the real launch flow on an old file whose backup fails, and the user continues with the new
    /// settings. Expected: the state the flow gives blocks edit mode: its entry is invalid with the flow's
    /// message, its save fails, and the store is neither read nor written. Why: the state the flow returns is
    /// the one that blocks edit mode.
    @Test("after a start that blocks the file, edit mode gets an invalid entry and no store access")
    func afterS3EditModeGetsNoAccess() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Self.oldFormatBytes.write(to: config)
            let store = ConfigStore(fileURL: config, write: { _, _ in throw WriteRefused() })
            let outcome = ConfigStartupFlow.run(store: store, asker: ContinueAsker())
            let startup = try #require(outcome.startup)
            try Self.expectNoAccess(after: startup, at: config)
        }
    }

    /// Input: the real launch flow on an old file whose first write puts another writer's file at the path,
    /// so the old file cannot be put back. Expected: the state the flow gives blocks edit mode, as after a
    /// failed backup. Why: this start can leave the path without a file, and a read of a missing file would
    /// start edit mode from memory and let a save create config.json.
    @Test("after a start with no old file at its path, edit mode gets an invalid entry and no store access")
    func afterS6EditModeGetsNoAccess() throws {
        try withTemporaryDirectory { folder in
            let config = folder.appending(path: "config.json")
            try Self.oldFormatBytes.write(to: config)
            let store = ConfigStore(
                fileURL: config,
                write: { data, url in
                    try Data("written by another writer".utf8).write(to: config)
                    try data.write(to: url, options: .atomic)
                })
            let outcome = ConfigStartupFlow.run(store: store, asker: ContinueAsker())
            let startup = try #require(outcome.startup)
            try Self.expectNoAccess(after: startup, at: config)
        }
    }

    /// Input: an old-format file in edit mode's store. Expected: the entry is invalid, and the message says that
    /// Touchbara asks at launch and no longer says that it sets the file aside. Why: the message must match the launch
    /// flow.
    @Test("the old-format message says Touchbara asks at launch")
    func oldFormatMessageSaysItAsks() throws {
        let files = CountingFiles(files: [Self.file: Self.oldFormatBytes])
        let entry = EditConfigEntry.read(fileURL: Self.file, access: files)
        guard case .invalid(let message) = entry else {
            Issue.record("expected an invalid entry, got \(entry)")
            return
        }
        #expect(message.contains("is in the old format"))
        #expect(message.contains("Touchbara asks at launch"))
        #expect(!message.contains("sets it aside"))
    }
}

/// The state and the message of a launch that a test has run through the flow: the startup of a `.started` outcome.
extension ConfigStartupOutcome {
    fileprivate var startup: ConfigStartup? {
        if case .started(let startup) = self {
            return startup
        }
        return nil
    }
}

/// Answers every question the way a user who keeps the new settings does.
private struct ContinueAsker: ConfigStartupAsker {
    func oldFileFound() -> OldFileFoundAnswer {
        .keepBackup
    }

    func backupFailed(reason: String) -> BackupFailedAnswer {
        .continueWithNewSettings
    }

    func oldSettingsKept(reason: String, backupName: String) -> OldSettingsKeptAnswer {
        .continueWithNewSettings
    }

    func confirmReplace() -> Bool {
        false
    }
}

/// The error of a write that the test refuses.
private struct WriteRefused: Error {}

/// An in-memory config file that counts each read and write that reaches it.
private final class CountingFiles: ConfigFileAccess, @unchecked Sendable {
    var files: [URL: Data]
    private(set) var reads = 0
    private(set) var writes = 0

    init(files: [URL: Data] = [:]) {
        self.files = files
    }

    func read(_ url: URL) throws -> Data? {
        reads += 1
        return files[url]
    }

    func write(_ data: Data, to url: URL) throws {
        writes += 1
        files[url] = data
    }
}
