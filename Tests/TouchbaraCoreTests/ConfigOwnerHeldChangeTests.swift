import Foundation
import Testing

@testable import TouchbaraCore

/// A change the config owner holds in memory is not lost at Edit Bar Done. A save that writes the file puts
/// the draft's groups and unused items in it together with the values the owner holds since the file last
/// agreed with it, which are the fields Edit Bar does not edit, and a field that differs only because another
/// hand wrote the file is not such a value. A save that writes nothing leaves the change held and the hold
/// where it was, and the owner keeps writing the file after a save that did write it.
@Suite("The config owner keeps a held change through an Edit Bar save")
struct ConfigOwnerHeldChangeTests {
    /// A session on the shown group of `config` with one item removed, which is the edit a save below makes.
    /// The remove is on its own line, since a mutating call cannot sit inside a check.
    private func edited(_ config: ConfigDocument) throws -> EditSession {
        var session = try EditFixtures.session(config, width: OwnerFixtures.editWidth)
        let outcome = session.remove(OwnerFixtures.removedItemID)
        #expect(outcome == .applied, "the edit was applied")
        return session
    }

    /// The function-keys items a session has removed its item from.
    private func keptFunctionKeys() -> [BarItem] {
        PrebuiltGroups.functionKeys.items.filter { $0.id != OwnerFixtures.removedItemID }
    }

    /// Input: a file whose `bar.returnSeconds` is 3, so the run holds `.fileHasWarnings`, one update that the
    /// owner holds in memory, an Edit Bar session that removes an item, and the save at Done. Expected:
    /// `.written`, the file on disk holds both the removed item and `appViewsTakeOver == false`, the document
    /// keeps that value, the hold is cleared, and the one event holds the document and the bytes now in the
    /// file. Why: a held change is not lost at Done; the save writes the held value of a field Edit Bar does
    /// not edit beside the draft's own groups.
    @Test("a written save keeps a held change")
    func aWrittenSaveKeepsAHeldChange() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == .fileHasWarnings, "the file warns about a value a write would overwrite")
        let held = owner.update { $0.appViewsTakeOver = false }
        #expect(held == .heldInMemory(.fileHasWarnings), "the file is never written over while it is held")
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let session = try edited(parsed.config)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .written)
        let onDisk = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(onDisk))
        let savedItems = try #require(reread.config.items(for: PrebuiltGroups.functionKeys.id))
        #expect(savedItems == keptFunctionKeys(), "the item the session removed is off the group")
        #expect(reread.config.appViewsTakeOver == false, "the held change reaches the file")
        #expect(owner.document.appViewsTakeOver == false, "the owner's document keeps the held change")
        #expect(owner.hold == nil, "a written save clears the hold")
        #expect(log.calls.count == 1, "one write reaches the file")
        let event = try #require(log.events(of: "Edit Bar").first)
        #expect(event.document.appViewsTakeOver == false, "the event holds the document of the write")
        #expect(event.data == onDisk, "the event holds the bytes now in the file")
    }

    /// Input: the same file, one held update that changes all seven fields the owner carries (`mainView`,
    /// `returnClicks`, `appMainViews`, `appViewsTakeOver`, `appearance`, `integrations` and `returnSeconds`), and
    /// the save at Done. Expected: `.written`, and the file on disk and the owner's document both hold the seven
    /// held values beside the removed item. Why: every field Edit Bar does not edit is carried by a written save,
    /// not only the ones the held update happened to change, and a field the carry leaves out loses its held
    /// value at Done.
    @Test("a written save keeps a held change of every other field")
    func aWrittenSaveKeepsAHeldChangeOfEveryOtherField() throws {
        let appViews = ["com.example.app": PrebuiltGroups.mediaKeys.id.rawValue]
        let look = Appearance(
            style: .glass, classicColor: HexColor(red: 0, green: 0, blue: 0), classicOpacity: 1,
            glassTint: nil, labels: false)
        let integrations: [String: JSONValue] = ["herdr": .bool(true)]
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == .fileHasWarnings)
        let held = owner.update { document in
            document.mainView = PrebuiltGroups.mediaKeys.id
            document.returnClicks = .two
            document.appMainViews = appViews
            document.appViewsTakeOver = false
            document.appearance = look
            document.integrations = integrations
            document.returnSeconds = 10
        }
        #expect(held == .heldInMemory(.fileHasWarnings), "the seven changes stay in memory")
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let session = try edited(parsed.config)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .written)
        let onDisk = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(onDisk))
        let savedItems = try #require(reread.config.items(for: PrebuiltGroups.functionKeys.id))
        #expect(savedItems == keptFunctionKeys(), "the item the session removed is off the group")
        #expect(reread.config.mainView == PrebuiltGroups.mediaKeys.id, "the held main view is in the file")
        #expect(reread.config.returnClicks == .two, "the held return clicks are in the file")
        #expect(reread.config.appMainViews == appViews, "the held app main views are in the file")
        #expect(reread.config.appViewsTakeOver == false, "the held app views switch is in the file")
        #expect(reread.config.appearance == look, "the held appearance is in the file")
        #expect(reread.config.integrations == integrations, "the held integrations are in the file")
        #expect(reread.config.returnSeconds == 10, "the held return time is in the file")
        #expect(
            owner.document.mainView == PrebuiltGroups.mediaKeys.id, "the document keeps the held main view")
        #expect(owner.document.returnClicks == .two, "the document keeps the held return clicks")
        #expect(owner.document.appMainViews == appViews, "the document keeps the held app main views")
        #expect(owner.document.appViewsTakeOver == false, "the document keeps the held app views switch")
        #expect(owner.document.appearance == look, "the document keeps the held appearance")
        #expect(owner.document.integrations == integrations, "the document keeps the held integrations")
        #expect(owner.document.returnSeconds == 10, "the document keeps the held return time")
        #expect(owner.hold == nil, "a written save clears the hold")
    }

    /// Input: a clean file the owner started on, another hand writes other valid bytes over it, one update
    /// that is held as `fileChanged`, a session opened on the file as it is now, and the save at Done.
    /// Expected: `.written`, the file keeps the hand edit of `mainView` and `returnClicks` beside the removed
    /// item, and `appViewsTakeOver == false` with it, since that one is the owner's own held change. Why: the
    /// file write is the session's own draft, so the hand edit is never put back to the stale launch values,
    /// while a value the owner itself holds since it last read the file still goes out.
    @Test("a hand edit is not taken for a held change")
    func aHandEditIsNotTakenForAHeldChange() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let foreign = try OwnerFixtures.cleanFile(OwnerFixtures.otherDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == nil, "the file at the start is the one the owner read")
        files.files[OwnerFixtures.fileURL] = foreign
        let held = owner.update { $0.appViewsTakeOver = false }
        #expect(held == .heldInMemory(.fileChanged), "a file another hand changed is never written over")
        let parsed = try #require(WarningFixtures.parsedFile(foreign))
        let session = try edited(parsed.config)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: foreign,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .written)
        let onDisk = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(onDisk))
        let savedItems = try #require(reread.config.items(for: PrebuiltGroups.functionKeys.id))
        #expect(savedItems == keptFunctionKeys(), "the item the session removed is off the group")
        #expect(reread.config.mainView == PrebuiltGroups.mediaKeys.id, "the hand edit of the main view stays")
        #expect(reread.config.returnClicks == .two, "the hand edit of the return clicks stays")
        #expect(reread.config.appViewsTakeOver == false, "the owner's own held change goes out with the save")
        #expect(owner.hold == nil, "a written save clears the hold")
    }

    /// Input: the file with the bad `bar.returnSeconds`, one held update, another hand changes the bytes of
    /// the file, and a save whose entry bytes are no longer the file. Expected: `.draftWritten(.fileChanged,
    /// draft:)`, the document keeps the held change, `hold` stays `.fileHasWarnings`, the config file is left
    /// as the foreign bytes and no subscriber is told. Why: only a write that reached the file takes the held
    /// change out, so a draft beside the file leaves the run as it was.
    @Test("a save beside the file keeps the held change held")
    func aSaveBesideTheFileKeepsTheHeldChangeHeld() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let foreign = Data("changed by another hand".utf8)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let held = owner.update { $0.appViewsTakeOver = false }
        #expect(held == .heldInMemory(.fileHasWarnings))
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        files.files[OwnerFixtures.fileURL] = foreign
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let session = try edited(parsed.config)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .draftWritten(.fileChanged, draft: OwnerFixtures.draftURL))
        #expect(owner.document.appViewsTakeOver == false, "the held change stays in the document")
        #expect(owner.hold == .fileHasWarnings, "a save that wrote nothing leaves the hold as it was")
        #expect(files.files[OwnerFixtures.fileURL] == foreign, "the config file is left as it is")
        #expect(OwnerFixtures.writtenNames(files) == ["config.draft.json"], "only the draft is written")
        #expect(log.calls.isEmpty, "a draft beside the file tells nobody")
    }

    /// Input: the file with the bad `bar.returnSeconds`, one held update, a session with no edit, and the
    /// save at Done. Expected: `.unchanged`, no write at all, the document keeps the held change and `hold`
    /// stays `.fileHasWarnings`. Why: a draft that equals the file writes nothing, so the held change stays
    /// held and the next write takes it out.
    @Test("an unchanged save keeps the held change held")
    func anUnchangedSaveKeepsTheHeldChangeHeld() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let held = owner.update { $0.appViewsTakeOver = false }
        #expect(held == .heldInMemory(.fileHasWarnings))
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let session = try EditFixtures.session(parsed.config, width: OwnerFixtures.editWidth)
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .unchanged)
        #expect(files.writes.isEmpty, "nothing is written, not even a backup or a draft")
        #expect(owner.document.appViewsTakeOver == false, "the held change stays in the document")
        #expect(owner.hold == .fileHasWarnings, "a save that wrote nothing leaves the hold as it was")
    }

    /// Input: a clean file, a session that removes an item and the save at Done, then one update. Expected:
    /// the save is `.written`, the update is `.written` and not held, the file holds both the removed item
    /// and `returnClicks == .two`, and `hold` is nil. Why: after a save that wrote, the owner's baseline is
    /// the bytes it wrote, so a later pin or Settings change still reaches the file.
    @Test("an update after an edit save still writes")
    func anUpdateAfterAnEditSaveStillWrites() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let session = try edited(owner.document)
        let saved = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(saved == .written)
        let outcome = owner.update { $0.returnClicks = .two }
        #expect(outcome == .written, "the file after the save is the one the owner just wrote")
        let onDisk = try #require(files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(onDisk))
        let savedItems = try #require(reread.config.items(for: PrebuiltGroups.functionKeys.id))
        #expect(savedItems == keptFunctionKeys(), "the item the session removed stays off the group")
        #expect(reread.config.returnClicks == .two, "the update after the save is written")
        #expect(owner.hold == nil)
    }
}
