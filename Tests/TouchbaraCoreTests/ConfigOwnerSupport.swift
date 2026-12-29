import CoreGraphics
import Foundation

@testable import TouchbaraCore

/// The parts the config owner tests share: the file path, the start state of a run, the bytes of the files
/// they write over, the counters that show whether the owner read or wrote, and the events of the writes it
/// made. This file holds no test.

/// A config file access that counts every read and write that reaches it and forwards each call to the store
/// it wraps, so a test can see whether the owner touched the file at all.
final class RecordingFiles: ConfigFileAccess, @unchecked Sendable {
    /// The store behind the recorder. A test reads its files and changes them while the run goes on.
    let files: FakeConfigFiles
    /// How many reads reached the store, the read at the start of the run included.
    private(set) var reads = 0
    /// How many writes reached the store.
    private(set) var writes = 0

    init(files: FakeConfigFiles = FakeConfigFiles()) {
        self.files = files
    }

    func read(_ url: URL) throws -> Data? {
        reads += 1
        return try files.read(url)
    }

    func write(_ data: Data, to url: URL) throws {
        writes += 1
        try files.write(data, to: url)
    }
}

/// Collects the write events of every subscriber of one owner, each with the name of the subscriber it
/// reached, so a test can see both what each subscriber was told and the order the owner called them in.
final class WriteLog: @unchecked Sendable {
    /// One call of one subscriber: the name of the subscriber and the event it was given.
    struct Call: Equatable {
        let name: String
        let event: ConfigWriteEvent
    }

    /// Every call in the order the owner made it.
    private(set) var calls: [Call] = []

    /// The names of the subscribers that were called, in the order they were called.
    var calledNames: [String] {
        calls.map { $0.name }
    }

    /// The handler to pass to `subscribe`, which records each event under `name`.
    func handler(_ name: String) -> (ConfigWriteEvent) -> Void {
        { (event: ConfigWriteEvent) in self.calls.append(Call(name: name, event: event)) }
    }

    /// The events the subscriber named `name` was given, in the order it got them.
    func events(of name: String) -> [ConfigWriteEvent] {
        calls.filter { $0.name == name }.map { $0.event }
    }
}

/// The file path, the start states and the file bytes of the config owner tests.
enum OwnerFixtures {
    /// The config file of these tests.
    static let fileURL = URL(fileURLWithPath: "/virtual/Touchbara/config.json")

    /// Where the save rule puts a draft beside the config file.
    static let draftURL = URL(fileURLWithPath: "/virtual/Touchbara/config.draft.json")

    /// The width the edit sessions of these tests are made at: the 148 point group switch leaves the row far
    /// more room than it needs, so an edit is applied and never refused for a full bar.
    static let editWidth: CGFloat = 1200

    /// The id of the item the edit sessions of these tests remove from the shown group.
    static let removedItemID = "esc"

    /// The document of a new file: the two prebuilt groups, the default height and the default appearance.
    static let baseDocument = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items)

    /// Another clean document, which a second hand writes over the file while the owner runs.
    static let otherDocument: ConfigDocument = {
        var document = baseDocument
        document.mainView = PrebuiltGroups.mediaKeys.id
        document.returnClicks = .two
        return document
    }()

    /// The unknown keys of a file a newer version wrote: one at the top level and one inside `bar`. The
    /// reader keeps both and names each once.
    static let keptKeys = KeptKeys(
        topLevel: ["note": .string("hello")], bar: ["shadow": .bool(true)])

    /// The custom item of the hand-edited group: a button that no prebuilt group holds.
    static let customItem = EditFixtures.button("notes", width: 90, title: "Notes")

    /// The hand-edited function-keys group: the group of `baseDocument` under a name that is not the prebuilt
    /// one, with `customItem` on it. A hand edit of the file keeps its own name and its own items.
    static let handEditedFunctionKeys = BarGroup(
        id: PrebuiltGroups.functionKeys.id, name: "My Keys", symbol: PrebuiltGroups.functionKeys.symbol,
        items: [customItem] + PrebuiltGroups.functionKeys.items)

    /// The prebuilt groups with `handEditedFunctionKeys` in place of the prebuilt function-keys group.
    static let handEditedGroups: [BarGroup] = PrebuiltGroups.all.map { group in
        group.id == handEditedFunctionKeys.id ? handEditedFunctionKeys : group
    }

    /// The document of a hand-edited file: the hand-edited groups and the two unknown keys above. Every
    /// warning of its read names a key the file keeps, so a write of it loses nothing.
    static let handEditedFileDocument = ConfigDocument(groups: handEditedGroups, kept: keptKeys)

    /// The bytes of a clean file that holds `document`: what `encoded()` writes, which the reader reads back
    /// with no warning.
    static func cleanFile(_ document: ConfigDocument) throws -> Data {
        try document.encoded()
    }

    /// The bytes of a file whose `bar.returnSeconds` is 3, a value the file does not allow: the reader warns
    /// about it and takes 5 for this run. The rest of the file is `document`.
    static func badReturnSecondsFile(_ document: ConfigDocument) throws -> Data {
        var edited = document
        edited.returnSeconds = 3
        return try edited.encoded()
    }

    /// The bytes of a file with the two unknown keys above and the prebuilt groups: a file the owner writes,
    /// since every warning of its read names a key it keeps.
    static func keptKeysFile() throws -> Data {
        try ConfigDocument(groups: PrebuiltGroups.all, kept: keptKeys).encoded()
    }

    /// The bytes of the hand-edited file above.
    static func handEditedFile() throws -> Data {
        try handEditedFileDocument.encoded()
    }

    /// The bytes of a file with one key inside its group, which the reader does not keep, so the next write
    /// would drop it.
    static let unknownGroupKeyFile = Data(
        #"{"version":2,"groups":[{"id":"coding","name":"Coding","color":"red","items":[]}]}"#.utf8)

    /// The bytes of an old-format file: version 1 keys and no version, as ConfigLoadOldFileTests writes one.
    static let oldFormatFile = Data(#"{"barHeight":40,"functionKeys":[],"controls":[]}"#.utf8)

    /// The start state of a run: `config` is what the file gave, `message` says why the file could not be
    /// used, `warnings` are the problems a usable file raised, and `access` says whether it may be used.
    static func startup(
        config: ConfigDocument, message: String? = nil, warnings: [ConfigWarning] = [],
        access: ConfigFileAccessState = .open
    ) -> ConfigStartup {
        ConfigStartup(config: config, message: message, note: nil, access: access, warnings: warnings)
    }

    /// The start state of a run whose file holds `bytes`, made the way the launch flow makes it: the config
    /// and the warnings the one reader reads from those bytes. A file that cannot be used gives the defaults
    /// and its reason, and a file in the old format gives the defaults with no reason, since the launch flow
    /// sets such a file aside before it starts and the owner finds the old format itself. No file gives the
    /// defaults.
    static func startup(on bytes: Data?) -> ConfigStartup {
        guard let bytes else {
            return startup(config: .defaults)
        }
        switch ConfigParser.parse(bytes) {
        case .document(let config):
            return startup(config: config)
        case .warned(let parsed):
            return startup(config: parsed.config, warnings: parsed.warnings)
        case .unusable(let message):
            return startup(config: .defaults, message: message)
        case .oldFormat:
            return startup(config: .defaults)
        }
    }

    /// The owner of a run that starts on `startup` and reads and writes the config file through `access`.
    static func owner(startup: ConfigStartup, access: any ConfigFileAccess) -> ConfigOwner {
        ConfigOwner(startup: startup, configURL: fileURL, locate: { $0 }, access: access)
    }

    /// The owner of a run whose file holds `bytes`, started on what the one reader reads from those bytes.
    static func owner(on bytes: Data?, access: any ConfigFileAccess) -> ConfigOwner {
        owner(startup: startup(on: bytes), access: access)
    }

    /// The file names of the writes `files` made, in the order they were made.
    static func writtenNames(_ files: FakeConfigFiles) -> [String] {
        files.writes.map { $0.url.lastPathComponent }
    }

    /// The returnSeconds a file of the parameterized test starts at: never the value the case writes, so the
    /// update is a change. 5 is the default, so the file starts at 60 for that case and at 5 for the rest.
    static func startingReturnSeconds(for seconds: Int) -> Int {
        seconds == ConfigDocument.defaultReturnSeconds ? 60 : ConfigDocument.defaultReturnSeconds
    }
}
