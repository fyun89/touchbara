import Foundation
import Testing

@testable import TouchbaraCore

/// The pin an Edit Bar save makes for one app: the view the app returns to. `ConfigOwner.saveEdit(pin:)`
/// applies it after the changes the owner holds are carried onto the draft, through `AppChoiceRule`, so the
/// rule decides and a pin the rule refuses writes nothing. These tests read the outcome, the owner and the
/// file only.
@Suite("An Edit Bar save applies the app pin it is given")
struct ConfigOwnerPinSaveTests {
    /// Chrome, whose copy the drafts below add and pin.
    private static let chrome = "com.google.Chrome"

    /// Safari, the other app whose entry a held change may hold.
    private static let safari = "com.apple.Safari"

    /// The id of the Chrome copy the drafts below add.
    private static let copyID = GroupID("chrome")!

    /// Function Keys, a group no app carries, so a pin to it is never refused by the app rule.
    private static let functionKeys = PrebuiltGroups.functionKeys.id

    /// A group id no document of these tests has.
    private static let missingGroup = GroupID("ghost-group")!

    /// The Chrome copy: one button, marked for `app`.
    private static func copy(app: String = chrome) -> BarGroup {
        BarGroup(
            id: copyID, name: "Chrome", symbol: "globe",
            items: [EditFixtures.button("notes", width: 90, title: "Notes")], app: app)
    }

    /// `base` with the Chrome copy added last, as an Edit Bar draft holds it.
    private static func withCopy(_ base: ConfigDocument, app: String = chrome) -> ConfigDocument {
        var document = base
        document.groups.append(copy(app: app))
        return document
    }

    /// The pin of `view` for Chrome.
    private static func chromePin(_ view: GroupID) -> ConfigOwner.AppPin {
        ConfigOwner.AppPin(bundleID: chrome, view: view)
    }

    /// The owner of a run whose file holds `bytes`, with the in-memory file store the owner writes to.
    private static func owner(on bytes: Data) -> (ConfigOwner, FakeConfigFiles) {
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        return (OwnerFixtures.owner(on: bytes, access: files), files)
    }

    /// The config the file holds after a write, read back with the one reader.
    private static func savedConfig(_ files: FakeConfigFiles) throws -> ConfigDocument {
        let onDisk = try #require(files.files[OwnerFixtures.fileURL])
        return try #require(WarningFixtures.parsedFile(onDisk)).config
    }

    /// Input: a file of the function-keys group, a draft that adds the Chrome copy, and a save that pins the
    /// copy for Chrome. Expected: the save writes once, and the file holds the copy with Chrome's entry
    /// naming it. Why: the copy and its pin reach the file in one write, so the bar never shows a copy the
    /// file does not pin.
    @Test("a save that makes the copy writes it with its pin in one write")
    func aSaveThatMakesTheCopyWritesItWithItsPin() throws {
        let loaded = OwnerFixtures.baseDocument
        let bytes = try OwnerFixtures.cleanFile(loaded)
        let (owner, files) = Self.owner(on: bytes)
        let outcome = owner.saveEdit(
            draft: Self.withCopy(loaded), loaded: loaded, entryData: bytes, fileURL: OwnerFixtures.fileURL,
            pin: Self.chromePin(Self.copyID))
        #expect(outcome == .written)
        // The save also writes config.json.bak first, so only the writes to config.json are counted.
        #expect(
            files.writes.filter { $0.url == OwnerFixtures.fileURL }.count == 1, "one write to config.json")
        let saved = try Self.savedConfig(files)
        #expect(saved.groups.contains { $0.id == Self.copyID && $0.app == Self.chrome }, "the copy is saved")
        #expect(saved.appMainViews[Self.chrome] == Self.copyID.rawValue, "Chrome's entry names the copy")
    }

    /// Input: a file that holds the Chrome copy and no pin for Chrome, an unchanged draft, and a save that
    /// pins the copy. Expected: the save writes the pin and leaves the groups as they were. Why: Done on an
    /// unchanged copy pins it again, so a copy the app no longer returns to comes back to it.
    @Test("a pin with no change to the groups writes the pin of the existing copy")
    func aPinWithNoChangeWritesThePin() throws {
        let loaded = Self.withCopy(OwnerFixtures.baseDocument)
        let bytes = try OwnerFixtures.cleanFile(loaded)
        let (owner, files) = Self.owner(on: bytes)
        let outcome = owner.saveEdit(
            draft: loaded, loaded: loaded, entryData: bytes, fileURL: OwnerFixtures.fileURL,
            pin: Self.chromePin(Self.copyID))
        #expect(outcome == .written)
        let saved = try Self.savedConfig(files)
        #expect(saved.appMainViews[Self.chrome] == Self.copyID.rawValue, "Chrome's entry names the copy")
        #expect(saved.groups == loaded.groups, "the groups are as they were")
    }

    /// Input: a file of the function-keys group, a draft equal to it, and no pin. Expected: `.unchanged`, no
    /// write, and the owner keeps its document. Why: an unchanged save writes nothing, so Done with no change
    /// leaves the file alone.
    @Test("a save of an unchanged draft with no pin writes nothing")
    func anUnchangedSaveWithNoPinWritesNothing() throws {
        let loaded = OwnerFixtures.baseDocument
        let bytes = try OwnerFixtures.cleanFile(loaded)
        let (owner, files) = Self.owner(on: bytes)
        let outcome = owner.saveEdit(
            draft: loaded, loaded: loaded, entryData: bytes, fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .unchanged)
        #expect(files.writes.isEmpty, "no write")
        #expect(owner.document == loaded, "the owner keeps its document")
    }

    /// Input: an unchanged draft with no Chrome copy, and a pin to a group no document has. Expected:
    /// `.unchanged` and no write, so Chrome gets no entry. Why: a pin names a group the document holds, and a
    /// missing one is no pin, as `PinWriter` refuses it.
    @Test("a pin to a group the draft does not hold writes nothing")
    func aPinToAMissingGroupWritesNothing() throws {
        let loaded = OwnerFixtures.baseDocument
        let bytes = try OwnerFixtures.cleanFile(loaded)
        let (owner, files) = Self.owner(on: bytes)
        let outcome = owner.saveEdit(
            draft: loaded, loaded: loaded, entryData: bytes, fileURL: OwnerFixtures.fileURL,
            pin: Self.chromePin(Self.missingGroup))
        #expect(outcome == .unchanged)
        #expect(files.writes.isEmpty, "no write")
    }

    /// Input: a file that holds a copy of Safari, an unchanged draft, and a save that pins that copy for
    /// Chrome. Expected: `.unchanged` and no write. Why: a group marked for another app may be pinned only
    /// for that app, so the rule leaves Chrome's entry alone.
    @Test("a pin of a group marked for another app writes nothing")
    func aPinOfAnotherAppsCopyWritesNothing() throws {
        let loaded = Self.withCopy(OwnerFixtures.baseDocument, app: Self.safari)
        let bytes = try OwnerFixtures.cleanFile(loaded)
        let (owner, files) = Self.owner(on: bytes)
        let outcome = owner.saveEdit(
            draft: loaded, loaded: loaded, entryData: bytes, fileURL: OwnerFixtures.fileURL,
            pin: Self.chromePin(Self.copyID))
        #expect(outcome == .unchanged)
        #expect(files.writes.isEmpty, "no write")
    }

    /// Input: a file with a warning about bar.returnSeconds, so the owner holds its changes in memory; a held
    /// pin that puts Safari on Function Keys; a draft that adds the Chrome copy; and a save that pins the
    /// copy for Chrome. Expected: the file holds both pins. Why: a held change is carried onto the draft, and
    /// the app pin replaces only the entry of its own app.
    @Test("a held pin for another app is written with the save's pin")
    func aHeldPinForAnotherAppSurvivesThePin() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let (owner, files) = Self.owner(on: bytes)
        let held = owner.update { $0.appMainViews[Self.safari] = Self.functionKeys.rawValue }
        #expect(held == .heldInMemory(.fileHasWarnings), "the pin stays in memory")
        let outcome = owner.saveEdit(
            draft: Self.withCopy(OwnerFixtures.baseDocument), loaded: OwnerFixtures.baseDocument,
            entryData: bytes,
            fileURL: OwnerFixtures.fileURL, pin: Self.chromePin(Self.copyID))
        #expect(outcome == .written)
        let saved = try Self.savedConfig(files)
        #expect(saved.appMainViews[Self.safari] == Self.functionKeys.rawValue, "Safari's held pin is written")
        #expect(saved.appMainViews[Self.chrome] == Self.copyID.rawValue, "Chrome's pin is written")
    }

    /// Input: the warned file of the test above, a held pin that puts Chrome on Function Keys, and a save
    /// that pins the Chrome copy. Expected: the file names the copy for Chrome. Why: the app pin replaces the
    /// held entry of its own app.
    @Test("a held pin for the same app is replaced by the save's pin")
    func aHeldPinForTheSameAppIsReplaced() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let (owner, files) = Self.owner(on: bytes)
        let held = owner.update { $0.appMainViews[Self.chrome] = Self.functionKeys.rawValue }
        #expect(held == .heldInMemory(.fileHasWarnings), "the pin stays in memory")
        let outcome = owner.saveEdit(
            draft: Self.withCopy(OwnerFixtures.baseDocument), loaded: OwnerFixtures.baseDocument,
            entryData: bytes,
            fileURL: OwnerFixtures.fileURL, pin: Self.chromePin(Self.copyID))
        #expect(outcome == .written)
        let saved = try Self.savedConfig(files)
        #expect(saved.appMainViews[Self.chrome] == Self.copyID.rawValue, "Chrome's pin is the copy")
    }

    /// Input: a file that cannot be written, neither the file nor its draft beside it, and a save with the
    /// copy pinned. Expected: `.failed`, no write, and the owner keeps its document and holds nothing new.
    /// Why: a failed save changes nothing in the running config, so the bar keeps the app's view until the
    /// save works.
    @Test("a failed save changes nothing in the owner")
    func aFailedSaveChangesNothingInTheOwner() throws {
        let loaded = OwnerFixtures.baseDocument
        let bytes = try OwnerFixtures.cleanFile(loaded)
        let (owner, files) = Self.owner(on: bytes)
        files.failingFileNames = ["config.json", "config.draft.json"]
        let outcome = owner.saveEdit(
            draft: Self.withCopy(loaded), loaded: loaded, entryData: bytes, fileURL: OwnerFixtures.fileURL,
            pin: Self.chromePin(Self.copyID))
        guard case .failed = outcome else {
            Issue.record("expected a failed save, got \(outcome)")
            return
        }
        // The backup copy is written before the failed write, so only config.json itself is checked.
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "config.json keeps its bytes")
        #expect(files.writes.allSatisfy { $0.url != OwnerFixtures.fileURL }, "no write reached config.json")
        #expect(owner.document == loaded, "the owner keeps its document")
        #expect(owner.hold == nil, "the owner holds nothing new")
    }

    /// Input: a file another hand changed after the session began, and a save with the copy pinned. Expected:
    /// the save writes a draft beside the file, the owner keeps its document, and the other hand's bytes stay
    /// in config.json. Why: a draft is not the file, so the running config must not take the copy or its pin.
    @Test("a draft written beside a changed file leaves the owner as it was")
    func aDraftBesideAChangedFileLeavesTheOwnerAsItWas() throws {
        let loaded = OwnerFixtures.baseDocument
        let entry = try OwnerFixtures.cleanFile(loaded)
        let changed = try OwnerFixtures.cleanFile(OwnerFixtures.otherDocument)
        let (owner, files) = Self.owner(on: entry)
        files.files[OwnerFixtures.fileURL] = changed
        let outcome = owner.saveEdit(
            draft: Self.withCopy(loaded), loaded: loaded, entryData: entry, fileURL: OwnerFixtures.fileURL,
            pin: Self.chromePin(Self.copyID))
        guard case .draftWritten(.fileChanged, _) = outcome else {
            Issue.record("expected a draft beside the changed file, got \(outcome)")
            return
        }
        #expect(owner.document == loaded, "the owner keeps its document")
        #expect(files.files[OwnerFixtures.fileURL] == changed, "config.json keeps the other hand's bytes")
    }

    /// Input: a save with the copy pinned that the file accepts. Expected: the one subscriber is told once,
    /// with the document that holds the pin and the bytes now in the file. Why: an open edit session rebases
    /// on that event, so it must carry the pinned document.
    @Test("a pinned save tells the subscribers the document with the pin")
    func aPinnedSaveTellsTheSubscribers() throws {
        let loaded = OwnerFixtures.baseDocument
        let bytes = try OwnerFixtures.cleanFile(loaded)
        let (owner, files) = Self.owner(on: bytes)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        _ = owner.saveEdit(
            draft: Self.withCopy(loaded), loaded: loaded, entryData: bytes, fileURL: OwnerFixtures.fileURL,
            pin: Self.chromePin(Self.copyID))
        let events = log.events(of: "Edit Bar")
        #expect(events.count == 1, "one event")
        let event = try #require(events.first)
        #expect(event.document.appMainViews[Self.chrome] == Self.copyID.rawValue, "the event holds the pin")
        #expect(event.data == files.files[OwnerFixtures.fileURL], "the event holds the bytes in the file")
    }
}
