import Foundation
import Testing

@testable import TouchbaraCore

/// The group the removal tests take away: media keys, the second of the two prebuilt groups.
private let removedGroup = PrebuiltGroups.mediaKeys.id

/// The group the removal tests keep: function keys, the group every edit session below shows.
private let keptGroup = PrebuiltGroups.functionKeys.id

/// A view name that no group of any document below has. A hand edit can write it into `bar.mainView`.
private let danglingName = "ghost-group"

/// The id of `danglingName`. It parses as a group id, so a document can hold it, but no group has it.
private let danglingView = GroupID(danglingName)!

/// A session on function keys of `config` with `group` removed. The removal is checked here, and the session
/// is returned for the save or the rebase that follows.
private func sessionRemoving(_ group: GroupID, from config: ConfigDocument) throws -> EditSession {
    var session = try EditFixtures.session(config, width: OwnerFixtures.editWidth)
    let outcome = session.removeGroup(group)
    #expect(outcome == .applied, "the group was removed")
    return session
}

/// A session on function keys of `config` with the item `OwnerFixtures.removedItemID` removed and no group
/// removed.
private func sessionEditingAnItem(_ config: ConfigDocument) throws -> EditSession {
    var session = try EditFixtures.session(config, width: OwnerFixtures.editWidth)
    let outcome = session.remove(OwnerFixtures.removedItemID)
    #expect(outcome == .applied, "the item was removed")
    return session
}

/// Saves the draft of `session` through `owner`, over the file bytes `entry` that the session started from.
private func saveDraft(_ session: EditSession, _ owner: ConfigOwner, over entry: Data?) -> EditSaveOutcome {
    owner.saveEdit(
        draft: session.resultingConfig, loaded: session.original, entryData: entry,
        fileURL: OwnerFixtures.fileURL)
}

/// The config the file at `OwnerFixtures.fileURL` holds now, read back with the one reader.
private func savedConfig(_ files: FakeConfigFiles) throws -> ConfigDocument {
    let onDisk = try #require(files.files[OwnerFixtures.fileURL])
    return try #require(WarningFixtures.parsedFile(onDisk)).config
}

/// Rebases `session` on the first write of the owner that `log` holds, and returns the bytes that write left
/// in the file.
private func rebased(_ session: inout EditSession, on log: WriteLog, entry: Data) throws -> Data {
    let event = try #require(log.events(of: "Edit Bar").first)
    let returned = session.rebase(onto: event, entryData: entry)
    return try #require(returned)
}

/// The text of `bar.mainView` in `bytes`, or nil when the file names no main view.
private func barMainView(in bytes: Data) throws -> String? {
    let object = try JSONSerialization.jsonObject(with: bytes)
    let root = try #require(object as? [String: Any])
    let bar = try #require(root["bar"] as? [String: Any])
    return bar["mainView"] as? String
}

/// The bytes of the defaults with `bar.mainView` set to `view`, as a hand edit of the file leaves them: every
/// other field is the one the app writes, and the one field is the text a person typed.
private func handWrittenFile(mainView view: String) throws -> Data {
    let object = try JSONSerialization.jsonObject(with: ConfigDocument.defaults.encoded())
    var root = try #require(object as? [String: Any])
    var bar = try #require(root["bar"] as? [String: Any])
    bar["mainView"] = view
    root["bar"] = bar
    return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
}

/// A group the user takes out in Edit Bar takes its pins with it, when the config owner saves the draft. The
/// main view and the app pins that name the removed group are not written, whether the owner held the pin in
/// memory or the file already held it. A dangling view the file has, which no group names, is never one of
/// them, and neither is a pin to a group the draft keeps or gets back.
@Suite("A removed group's pins are not written by a save")
struct ConfigOwnerGroupRemovalTests {
    /// Input: a file with `bar.returnSeconds` 3, so the owner holds its changes, a held update that puts the
    /// main view on media keys and sets return clicks to two, and a save of a draft that takes media keys
    /// away. Expected: `.written`, the file has no main view and only function keys, the other held change is
    /// in the file, and the owner holds neither the pin nor the group. Why: the held pin names a group the
    /// draft takes away, so writing it would leave the file pointing at a group it no longer holds.
    @Test("a pin held in memory to a group the draft removes is not written")
    func aPinHeldInMemoryToARemovedGroupIsNotWritten() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == .fileHasWarnings, "the file warns, so the owner holds its changes")
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let session = try sessionRemoving(removedGroup, from: parsed.config)
        let held = owner.update { document in
            document.mainView = removedGroup
            document.returnClicks = .two
        }
        #expect(held == .heldInMemory(.fileHasWarnings), "the pin is kept in memory, not written")
        #expect(saveDraft(session, owner, over: bytes) == .written)
        let config = try savedConfig(files)
        #expect(config.mainView == nil, "the held pin to the removed group is not written")
        #expect(config.groups.map(\.id) == [keptGroup], "the removal is in the file")
        #expect(config.returnClicks == .two, "the other held change is in the file")
        #expect(owner.document.mainView == nil, "the owner holds the document it wrote, with no pin")
        #expect(owner.hold == nil, "a written save clears the hold")
    }

    /// Input: the same warned file, and a held update of three app pins: Safari to media keys, Notes to
    /// function keys and "com.example.app" to the app view. The save takes media keys away. Expected:
    /// `.written`, and the file holds exactly the two pins that name no removed group. Why: an app pin to the
    /// removed group is dropped like the main view, while a pin to a kept group and a pin to the app view,
    /// which is no group, stay.
    @Test("held app pins to a removed group are not written and the other pins stay")
    func heldAppPinsToARemovedGroupAreNotWrittenAndTheOthersStay() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let session = try sessionRemoving(removedGroup, from: parsed.config)
        let pins = [
            "com.apple.Safari": removedGroup.rawValue,
            "com.apple.Notes": keptGroup.rawValue,
            "com.example.app": GroupID.appView.rawValue
        ]
        let held = owner.update { $0.appMainViews = pins }
        #expect(held == .heldInMemory(.fileHasWarnings), "the pins are kept in memory, not written")
        #expect(saveDraft(session, owner, over: bytes) == .written)
        let expected = ["com.apple.Notes": keptGroup.rawValue, "com.example.app": GroupID.appView.rawValue]
        let config = try savedConfig(files)
        #expect(config.appMainViews == expected, "only the pins that name no removed group are written")
        #expect(owner.document.appMainViews == expected, "the owner holds the pins it wrote")
    }

    /// Input: the same warned file, a held update that puts the main view on function keys, which the draft
    /// keeps, and a save that takes media keys away. Expected: `.written`, and the file names function keys
    /// as its main view. Why: a removal drops only the pins to the group it took away, so a held pin to a
    /// kept group is written as before.
    @Test("a held pin to a group the draft keeps is written")
    func aHeldPinToAKeptGroupIsWritten() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        let session = try sessionRemoving(removedGroup, from: parsed.config)
        let held = owner.update { $0.mainView = keptGroup }
        #expect(held == .heldInMemory(.fileHasWarnings))
        #expect(saveDraft(session, owner, over: bytes) == .written)
        let config = try savedConfig(files)
        #expect(config.mainView == keptGroup, "the held pin to the kept group is in the file")
        #expect(config.groups.map(\.id) == [keptGroup], "the removal is in the file")
        #expect(owner.document.mainView == keptGroup, "the owner keeps the pin it holds")
    }

    /// Input: the same warned file, a session that removes an item of function keys, removes media keys and
    /// gets media keys back, a held update that puts the main view on media keys, and a save. Expected:
    /// `.written`, and the file names media keys as its main view and holds both groups in order. Why: a
    /// group the draft holds again at the save is not a removed group, so a pin to it is not dropped (the
    /// removed ids are those the start has and the draft lacks).
    @Test("a held pin to a group the draft removes and then gets back is written")
    func aHeldPinToAGroupTheDraftGetsBackIsWritten() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        var session = try EditFixtures.session(parsed.config, width: OwnerFixtures.editWidth)
        let item = session.remove(OwnerFixtures.removedItemID)
        #expect(item == .applied, "the item was removed")
        let group = session.removeGroup(removedGroup)
        #expect(group == .applied, "the group was removed")
        let restored = session.restoreGroup(removedGroup)
        #expect(restored == .applied, "the group came back")
        let held = owner.update { $0.mainView = removedGroup }
        #expect(held == .heldInMemory(.fileHasWarnings))
        #expect(saveDraft(session, owner, over: bytes) == .written)
        let config = try savedConfig(files)
        #expect(config.mainView == removedGroup, "the pin to the group the draft holds again is written")
        #expect(config.groups.map(\.id) == [keptGroup, removedGroup], "both groups are in the file, in order")
        #expect(config.items(for: keptGroup)?.contains { $0.id == OwnerFixtures.removedItemID } == false)
    }

    /// Input: a clean file that names media keys as its main view and as the app pin of Safari, next to a pin
    /// of Notes to function keys, and a save that takes media keys away with no held change. Expected:
    /// `.written`, the file names no main view, and its only app pin is the one to function keys. Why: a pin
    /// the file holds to the removed group is dropped as the removal is applied, so the file is left pointing
    /// at no removed group.
    @Test("a pin the file already holds to the removed group is dropped by the save")
    func aPinTheFileAlreadyHoldsToTheRemovedGroupIsDroppedBySave() throws {
        var document = OwnerFixtures.baseDocument
        document.mainView = removedGroup
        document.appMainViews = [
            "com.apple.Safari": removedGroup.rawValue, "com.apple.Notes": keptGroup.rawValue
        ]
        let bytes = try OwnerFixtures.cleanFile(document)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == nil, "the clean file lets the owner write")
        let session = try sessionRemoving(removedGroup, from: owner.document)
        #expect(saveDraft(session, owner, over: bytes) == .written)
        let config = try savedConfig(files)
        #expect(config.mainView == nil, "the file's own pin to the removed group is dropped")
        #expect(
            config.appMainViews == ["com.apple.Notes": keptGroup.rawValue], "the pin to a kept group stays")
    }

    /// Input: a clean file whose main view and app pin of Safari both name `danglingName`, which no group
    /// holds, and a save that takes media keys away. Expected: `.written`, and the file keeps both dangling
    /// values as they were. Why: the drop removes the views that name the removed group, and a dangling id
    /// the file already had is not one of them.
    @Test("a dangling main view and app pin survive the removal of another group")
    func aDanglingViewSurvivesTheRemovalOfAnotherGroup() throws {
        var document = OwnerFixtures.baseDocument
        document.mainView = danglingView
        document.appMainViews = ["com.apple.Safari": danglingName]
        let bytes = try OwnerFixtures.cleanFile(document)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == nil, "the clean file lets the owner write")
        let session = try sessionRemoving(removedGroup, from: owner.document)
        #expect(saveDraft(session, owner, over: bytes) == .written)
        let config = try savedConfig(files)
        #expect(config.mainView == danglingView, "the dangling main view is not one of the removed ids")
        #expect(config.appMainViews == ["com.apple.Safari": danglingName], "the dangling app pin stays")
    }

    /// Input: a file a hand edit wrote, whose `bar.mainView` is `danglingName`, and a save of an edit that
    /// takes one item off function keys and no group. Expected: `.written`, the text of `bar.mainView` in the
    /// file is still `danglingName`, and the owner's document holds the same main view. Why: a dangling id
    /// the user's file already had is not the id of a removed group, so the save leaves the field exactly as
    /// it was.
    @Test("a hand-written dangling mainView with no removal survives the save byte-for-byte in that field")
    func aHandWrittenDanglingMainViewSurvivesTheSaveByteForByte() throws {
        let bytes = try handWrittenFile(mainView: danglingName)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == nil, "the hand-written file reads clean, so the owner may write it")
        #expect(owner.document.mainView == danglingView, "the owner reads the dangling main view")
        let session = try sessionEditingAnItem(owner.document)
        #expect(saveDraft(session, owner, over: bytes) == .written)
        let field = try barMainView(in: try #require(files.files[OwnerFixtures.fileURL]))
        #expect(field == danglingName, "the field holds the same text the hand edit wrote")
        let config = try savedConfig(files)
        #expect(config.items(for: keptGroup)?.contains { $0.id == OwnerFixtures.removedItemID } == false)
        #expect(owner.document.mainView == danglingView, "the owner keeps the view it was given")
    }
}

/// An open Edit Bar session rebases on a write the owner makes while the session is open. The pin the owner
/// writes to the group the session removed is dropped at the rebase, while a pin to a group the draft keeps
/// or gets back stays, and so does a dangling view.
@Suite("An open edit session drops a removed group's pins when it rebases")
struct ConfigOwnerGroupRemovalRebaseTests {
    /// Input: a clean file, a session that takes media keys away, and a write the owner makes while the
    /// session is open, which sets the main view to media keys. The app rebases the session on that write,
    /// then saves at Done. Expected: the rebased draft holds no main view, and the saved file holds no main
    /// view and only function keys. Why: the owner's pin names a group the session has taken away, so the
    /// rebase drops the pin and the save never writes it.
    @Test("a pin the owner writes mid-session to a removed group is dropped at rebase")
    func aPinWrittenMidSessionToARemovedGroupIsDroppedAtRebase() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        var session = try sessionRemoving(removedGroup, from: owner.document)
        let pinned = owner.update { $0.mainView = removedGroup }
        #expect(pinned == .written, "the owner writes the pin while the session is open")
        let entry = try rebased(&session, on: log, entry: bytes)
        #expect(
            session.resultingConfig.mainView == nil, "the rebased draft holds no pin to the removed group")
        #expect(
            saveDraft(session, owner, over: entry) == .written, "the save writes over the file, not beside it"
        )
        let config = try savedConfig(files)
        #expect(config.mainView == nil, "the file holds no pin to the removed group")
        #expect(config.groups.map(\.id) == [keptGroup], "the removal is in the file")
        #expect(owner.document.mainView == nil, "the owner holds the document it wrote, with no pin")
    }

    /// Input: a clean file, a session that takes media keys away, and a write the owner makes while the
    /// session is open, which sets two app pins: Safari to media keys and Notes to function keys. The app
    /// rebases and saves. Expected: the rebased draft and the saved file hold only the pin to Notes. Why: an
    /// app pin to the removed group is dropped at the rebase like the main view, and a pin to a group the
    /// draft keeps stays.
    @Test("app pins the owner writes mid-session to a removed group are dropped at rebase")
    func appPinsWrittenMidSessionToARemovedGroupAreDroppedAtRebase() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        var session = try sessionRemoving(removedGroup, from: owner.document)
        let pins = ["com.apple.Safari": removedGroup.rawValue, "com.apple.Notes": keptGroup.rawValue]
        let pinned = owner.update { $0.appMainViews = pins }
        #expect(pinned == .written, "the owner writes the pins while the session is open")
        let entry = try rebased(&session, on: log, entry: bytes)
        let expected = ["com.apple.Notes": keptGroup.rawValue]
        #expect(
            session.resultingConfig.appMainViews == expected,
            "the rebased draft drops the pin to the removed group")
        #expect(saveDraft(session, owner, over: entry) == .written)
        let config = try savedConfig(files)
        #expect(config.appMainViews == expected, "the file holds only the pin to the kept group")
    }

    /// Input: a clean file, a session that takes media keys away, and a write the owner makes while the
    /// session is open, which sets the main view to function keys, a group the draft keeps. The app rebases
    /// and saves. Expected: the rebased draft and the saved file hold function keys as the main view. Why: a
    /// pin to a group that stays is not a pin to a removed group, so the rebase keeps it.
    @Test("a pin the owner writes mid-session to a group the draft keeps survives the rebase")
    func aPinWrittenMidSessionToAKeptGroupSurvivesTheRebase() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        var session = try sessionRemoving(removedGroup, from: owner.document)
        let pinned = owner.update { $0.mainView = keptGroup }
        #expect(pinned == .written, "the owner writes the pin while the session is open")
        let entry = try rebased(&session, on: log, entry: bytes)
        #expect(
            session.resultingConfig.mainView == keptGroup, "a pin to a group the draft keeps is not dropped")
        #expect(saveDraft(session, owner, over: entry) == .written)
        let config = try savedConfig(files)
        #expect(config.mainView == keptGroup, "the file names the kept group as its main view")
    }

    /// Input: a clean file, a session that takes media keys away and gets them back with one item of function
    /// keys removed, and a write the owner makes while the session is open, which sets the main view to media
    /// keys. The app rebases and saves. Expected: the rebased draft and the saved file name media keys as the
    /// main view, and the file holds both groups. Why: a group the draft holds again is not removed, so a pin
    /// to it is not dropped.
    @Test("a pin the owner writes mid-session to a group the draft gets back survives the rebase")
    func aPinWrittenMidSessionToAGroupTheDraftGetsBackSurvivesTheRebase() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        var session = try EditFixtures.session(owner.document, width: OwnerFixtures.editWidth)
        let item = session.remove(OwnerFixtures.removedItemID)
        #expect(item == .applied, "the item was removed")
        let group = session.removeGroup(removedGroup)
        #expect(group == .applied, "the group was removed")
        let restored = session.restoreGroup(removedGroup)
        #expect(restored == .applied, "the group came back")
        let pinned = owner.update { $0.mainView = removedGroup }
        #expect(pinned == .written, "the owner writes the pin while the session is open")
        let entry = try rebased(&session, on: log, entry: bytes)
        #expect(
            session.resultingConfig.mainView == removedGroup, "a pin to the group the draft holds again stays"
        )
        #expect(saveDraft(session, owner, over: entry) == .written)
        let config = try savedConfig(files)
        #expect(config.mainView == removedGroup, "the file names the group the draft holds again")
        #expect(config.groups.map(\.id) == [keptGroup, removedGroup], "both groups are in the file, in order")
    }

    /// Input: a clean file, a session that takes media keys away, and a write the owner makes while the
    /// session is open, which sets the main view to `danglingName`, a name no group of the file holds. The
    /// app rebases and saves. Expected: the rebased draft and the saved file keep `danglingName` as the main
    /// view. Why: the rebase drops only the views of the groups the session removed, so a dangling id the
    /// owner wrote survives as one the file had would.
    @Test("a dangling view the owner writes mid-session survives the rebase")
    func aDanglingViewWrittenMidSessionSurvivesTheRebase() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        var session = try sessionRemoving(removedGroup, from: owner.document)
        let pinned = owner.update { $0.mainView = danglingView }
        #expect(pinned == .written, "the owner writes the dangling view while the session is open")
        let entry = try rebased(&session, on: log, entry: bytes)
        #expect(session.resultingConfig.mainView == danglingView, "the rebased draft keeps the dangling view")
        #expect(saveDraft(session, owner, over: entry) == .written)
        let config = try savedConfig(files)
        #expect(config.mainView == danglingView, "the file keeps the dangling main view")
    }

    /// Input: a clean file, a session that takes media keys away, and a write the owner makes while the session
    /// is open, which sets the Secondary Group to media keys, the group the session removed. The app rebases and
    /// saves at Done. Expected: the rebased draft and the saved file hold no Secondary Group. Why: the Secondary
    /// Group names a group the session has taken away, so the rebase drops it as it drops a main view, and the save
    /// never writes it.
    @Test("a Secondary Group the owner writes mid-session to a removed group is dropped at rebase")
    func aSecondaryGroupWrittenMidSessionToARemovedGroupIsDroppedAtRebase() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        var session = try sessionRemoving(removedGroup, from: owner.document)
        let written = owner.update { $0.secondaryGroup = removedGroup }
        #expect(written == .written, "the owner writes the Secondary Group while the session is open")
        let entry = try rebased(&session, on: log, entry: bytes)
        #expect(session.resultingConfig.secondaryGroup == nil, "the rebased draft holds no Secondary Group")
        #expect(saveDraft(session, owner, over: entry) == .written)
        let config = try savedConfig(files)
        #expect(config.secondaryGroup == nil, "the file holds no Secondary Group to the removed group")
        #expect(config.groups.map(\.id) == [keptGroup], "the removal is in the file")
    }

    /// Input: a clean file, a session that takes media keys away, and a write the owner makes while the session is
    /// open, which sets the Secondary Group to function keys, a group the draft keeps. The app rebases and saves.
    /// Expected: the rebased draft and the saved file hold function keys as the Secondary Group. Why: a Secondary Group
    /// to a group that stays is not one to a removed group, so the rebase keeps it, as it keeps a main view.
    @Test("a Secondary Group the owner writes mid-session to a kept group survives the rebase")
    func aSecondaryGroupWrittenMidSessionToAKeptGroupSurvivesTheRebase() throws {
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let log = WriteLog()
        owner.subscribe(log.handler("Edit Bar"))
        var session = try sessionRemoving(removedGroup, from: owner.document)
        let written = owner.update { $0.secondaryGroup = keptGroup }
        #expect(written == .written, "the owner writes the Secondary Group while the session is open")
        let entry = try rebased(&session, on: log, entry: bytes)
        #expect(
            session.resultingConfig.secondaryGroup == keptGroup, "the rebased draft keeps the Secondary Group"
        )
        #expect(saveDraft(session, owner, over: entry) == .written)
        let config = try savedConfig(files)
        #expect(config.secondaryGroup == keptGroup, "the file keeps the Secondary Group")
    }
}
