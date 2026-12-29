import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// The config owner writes the config file from another window or another version of the app, and an open
/// edit session has to follow the file without losing the edits the user made in it.
/// `EditSession.rebase(onto:entryData:)` is that move, and `ConfigWriteEvent` is what the owner tells the
/// session after its write reached the file.
@Suite("An open edit session rebases on a write of the config owner")
struct EditSessionRebaseTests {
    /// The width of every session below. The two 100 point buttons and the 148 point group switch leave the
    /// 1200 points far more than the row needs, so an edit is applied rather than refused for a full bar.
    private static let editWidth: CGFloat = 1200

    /// The bytes of the file as it was when the session started, which is also the bytes the first write
    /// below replaced.
    private static let entry = Data("the file when the session started".utf8)

    /// The bytes a write of the config owner leaves in the file, which most of the events below hold.
    private static let writtenBytes = Data("written bytes".utf8)

    /// The config the sessions below start from: the two fixture groups, no unused items, the default
    /// height and the default appearance.
    private static let startConfig = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())

    /// The groups of every written document below: the groups the session started from. A write of the
    /// config owner changes the rest of the file, so the groups stay the question of the session.
    private static let startGroups = startConfig.groups

    /// The item the edits below remove from the shown group. It is a custom button that no prebuilt group
    /// holds, so removing it keeps it in `unused` (EditRules.isKept).
    private static let removedItem = EditFixtures.button("a")

    /// What the shown group holds once `removedItem` is off it.
    private static let remainingItems = [EditFixtures.button("b")]

    /// An unused item a written document holds, which no edit below put there.
    private static let foreignUnused = EditFixtures.button("foreign-unused", width: 70, title: "Foreign")

    /// The appearance of a written document: glass with a tint, a classic colour and an opacity that are
    /// not the defaults, and labels off, as the field survival tests use them.
    private static let writtenAppearance = Appearance(
        style: .glass, classicColor: HexColor(red: 12, green: 34, blue: 56), classicOpacity: 0.8,
        glassTint: HexColor(red: 200, green: 30, blue: 90), labels: false)

    /// One unknown key in each of the five sections a kept key sits in, as a file from a newer version
    /// holds them.
    private static let writtenKept = KeptKeys(
        topLevel: ["note": .string("kept as read")], bar: ["shadow": .bool(true)],
        appearance: ["gloss": .number(3)], classic: ["hue": .string("#123456")],
        glass: ["wash": .array([.number(1), .number(2)])])

    /// The file name of the save in the last test.
    private let fileURL = URL(fileURLWithPath: "/virtual/Touchbara/config.json")

    /// The document the config owner writes: the groups the session started from, and every other field at
    /// a value the file allows that the session never edits, so a rebase that took a stale field shows up.
    /// Each argument names one field, and a test that needs another value passes it.
    private static func written(
        unused: [BarItem] = [], mainView: GroupID? = PrebuiltGroups.mediaKeys.id,
        returnSeconds: Int = 30, returnClicks: ReturnClicks = .one, kept: KeptKeys = .empty
    ) -> ConfigDocument {
        ConfigDocument(
            barHeight: 52, appearance: writtenAppearance, groups: startGroups, unused: unused,
            integrations: ["token": .string("abc-123")], mainView: mainView,
            appMainViews: ["com.apple.Safari": "web"], appViewsTakeOver: false,
            returnSeconds: returnSeconds, returnClicks: returnClicks, kept: kept)
    }

    /// Input: a session with no edits, and a write whose document sets mainView and returnSeconds 10 over
    /// the bytes the session started from. Expected: the draft and the original both become that document,
    /// the draft stays clean, and the call returns the bytes of the write. Why: a session with no edit of
    /// its own has nothing to keep, so it takes the file as the config owner wrote it.
    @Test("an untouched session takes the written document")
    func anUntouchedSessionTakesTheWrittenDocument() throws {
        var session = try EditFixtures.session(Self.startConfig, width: Self.editWidth)
        let document = Self.written(returnSeconds: 10)
        let event = ConfigWriteEvent(document: document, data: Self.writtenBytes, previousData: Self.entry)
        let returned = session.rebase(onto: event, entryData: Self.entry)
        #expect(session.resultingConfig == document, "the draft is the written document")
        #expect(session.original == document, "the original is the written document")
        #expect(session.resultingConfig.mainView == PrebuiltGroups.mediaKeys.id, "mainView")
        #expect(session.resultingConfig.returnSeconds == 10, "returnSeconds")
        #expect(session.layer == PrebuiltGroups.functionKeys.id, "the shown group stays")
        #expect(session.barWidth == Self.editWidth, "the bar width stays")
        #expect(!session.isDirty, "an untouched session stays clean")
        #expect(returned == event.data, "the bytes a save checks against from now on")
    }

    /// Input: a session that removes "a" from the shown group, then a write of a document with the same
    /// groups and a main view. Expected: the item is still off the group, the draft holds the main view of
    /// the file, the draft is dirty and the original is the written document. Why: the session's own edit
    /// stays an edit, so a write that does not touch the groups does not put the item back.
    @Test("a removed item stays removed")
    func aRemovedItemStaysRemoved() throws {
        var session = try EditFixtures.session(Self.startConfig, width: Self.editWidth)
        #expect(session.remove(Self.removedItem.id) == .applied, "the edit was applied")
        let document = Self.written()
        let event = ConfigWriteEvent(document: document, data: Self.writtenBytes, previousData: Self.entry)
        let returned = session.rebase(onto: event, entryData: Self.entry)
        #expect(session.items == Self.remainingItems, "the removed item stays off the group")
        #expect(session.resultingConfig.mainView == PrebuiltGroups.mediaKeys.id, "mainView")
        #expect(session.resultingConfig.barHeight == 52, "the height comes from the file")
        #expect(session.isDirty, "the edit still differs from the new original")
        #expect(session.original == document, "the original is the written document")
        #expect(returned == event.data, "the bytes a save checks against from now on")
    }

    /// Input: a session whose remove puts the custom item in `unused`, then a write whose document holds an
    /// unused item of its own. Expected: the removed item is still the only unused item and the file's own
    /// one is gone, while the other fields come from the file. Why: an edit reaches `unused` as well as
    /// the groups, so a write does not undo it.
    @Test("edited unused is kept")
    func editedUnusedIsKept() throws {
        var session = try EditFixtures.session(Self.startConfig, width: Self.editWidth)
        #expect(session.remove(Self.removedItem.id) == .applied, "the edit was applied")
        let document = Self.written(unused: [Self.foreignUnused], returnClicks: .timer)
        let event = ConfigWriteEvent(document: document, data: Self.writtenBytes, previousData: Self.entry)
        let returned = session.rebase(onto: event, entryData: Self.entry)
        #expect(session.resultingConfig.unused == [Self.removedItem], "the session's unused stays")
        #expect(session.items == Self.remainingItems, "the edit of the group stays")
        #expect(session.resultingConfig.integrations == ["token": .string("abc-123")], "integrations")
        #expect(session.resultingConfig.returnClicks == .timer, "returnClicks")
        #expect(session.isDirty, "the edit still differs from the new original")
        #expect(returned == event.data, "the bytes a save checks against from now on")
    }

    /// Input: a session with no edits, and a write whose document differs from the session's start in the
    /// height, the appearance, the integrations, mainView, appMainViews, appViewsTakeOver, returnSeconds,
    /// returnClicks and the kept keys. Expected: the draft equals that document field by field. Why: a
    /// field the session never edits takes the value of the file, so a hand edit of any of them survives
    /// into the next save.
    @Test("every other field comes from the event")
    func everyOtherFieldComesFromTheEvent() throws {
        var session = try EditFixtures.session(Self.startConfig, width: Self.editWidth)
        let document = Self.written(returnClicks: .two, kept: Self.writtenKept)
        let event = ConfigWriteEvent(document: document, data: Self.writtenBytes, previousData: Self.entry)
        let returned = session.rebase(onto: event, entryData: Self.entry)
        #expect(session.resultingConfig == document, "the whole draft")
        #expect(session.resultingConfig.barHeight == 52, "the height")
        #expect(session.resultingConfig.appearance == Self.writtenAppearance, "the appearance")
        #expect(session.resultingConfig.integrations == ["token": .string("abc-123")], "integrations")
        #expect(session.resultingConfig.mainView == PrebuiltGroups.mediaKeys.id, "mainView")
        #expect(session.resultingConfig.appMainViews == ["com.apple.Safari": "web"], "appMainViews")
        #expect(session.resultingConfig.appViewsTakeOver == false, "appViewsTakeOver")
        #expect(session.resultingConfig.returnSeconds == 30, "returnSeconds")
        #expect(session.resultingConfig.returnClicks == .two, "returnClicks")
        #expect(session.resultingConfig.kept == Self.writtenKept, "the kept keys")
        #expect(returned == event.data, "the bytes a save checks against from now on")
    }

    /// Input: a session with an edit, and a write whose previous bytes are the file the session started
    /// from while the caller passes different bytes, so another hand changed the file since the session
    /// started. Expected: nothing moves, the session equals the value it had before the call, and the
    /// bytes it was passed come back. Why: a foreign change stays a change, so the next save writes the
    /// draft beside the file instead of over it.
    @Test("a foreign change stays a change")
    func aForeignChangeStaysAChange() throws {
        var session = try EditFixtures.session(Self.startConfig, width: Self.editWidth)
        #expect(session.remove(Self.removedItem.id) == .applied, "the edit was applied")
        let foreign = Data("changed by another hand".utf8)
        let document = Self.written()
        let event = ConfigWriteEvent(document: document, data: Self.writtenBytes, previousData: Self.entry)
        let before = session
        let returned = session.rebase(onto: event, entryData: foreign)
        #expect(session == before, "the whole session is untouched")
        #expect(session.original == Self.startConfig, "the original is still the session's start")
        #expect(returned == foreign, "the entry bytes come back as given")
    }

    /// Input: a session whose entry bytes are nil, since there was no file when it started, and a write
    /// that also saw no previous bytes. Expected: the session takes the document and the call returns the
    /// bytes of the write. Why: two nils agree, so the owner created the file and the session follows it.
    @Test("no file before and no file entry rebases")
    func noFileBeforeAndNoFileEntryRebases() throws {
        var session = try EditFixtures.session(Self.startConfig, width: Self.editWidth)
        let document = Self.written()
        let event = ConfigWriteEvent(document: document, data: Self.writtenBytes, previousData: nil)
        let returned = session.rebase(onto: event, entryData: nil)
        #expect(session.resultingConfig == document, "the draft is the written document")
        #expect(session.original == document, "the original is the written document")
        #expect(!session.isDirty, "an untouched session stays clean")
        #expect(returned == event.data, "the bytes a save checks against from now on")
    }

    /// Input: a session whose entry bytes are the file it read, and a write whose previous bytes are nil
    /// because the file was gone when the owner wrote it. Expected: nothing moves and the entry bytes come
    /// back. Why: nil and bytes disagree, so the file the owner replaced is not the file the session
    /// started from.
    @Test("a missing file before but bytes in session does not rebase")
    func aMissingFileBeforeButBytesInSessionDoesNotRebase() throws {
        var session = try EditFixtures.session(Self.startConfig, width: Self.editWidth)
        let document = Self.written()
        let event = ConfigWriteEvent(document: document, data: Self.writtenBytes, previousData: nil)
        let before = session
        let returned = session.rebase(onto: event, entryData: Self.entry)
        #expect(session == before, "the whole session is untouched")
        #expect(returned == Self.entry, "the entry bytes come back as given")
    }

    /// Input: a session on the function-keys group, and a write whose document holds one group with
    /// another id. Expected: nothing moves and the entry bytes come back. Why: the group the popup shows is
    /// gone from the file, so the session has nothing left to show and refuses the write.
    @Test("a shown group that is gone refuses the rebase")
    func aShownGroupThatIsGoneRefusesTheRebase() throws {
        var session = try EditFixtures.session(Self.startConfig, width: Self.editWidth)
        let document = ConfigDocument(
            groups: [BarGroup(id: GroupID("coding")!, name: "Coding", items: [Self.removedItem])])
        let event = ConfigWriteEvent(document: document, data: Self.writtenBytes, previousData: Self.entry)
        let before = session
        let returned = session.rebase(onto: event, entryData: Self.entry)
        #expect(session == before, "the whole session is untouched")
        #expect(session.layer == PrebuiltGroups.functionKeys.id, "the shown group stays")
        #expect(returned == Self.entry, "the entry bytes come back as given")
    }

    /// Input: a session with an edit, and two writes in a row where the second one replaces the bytes the
    /// first wrote and sets returnClicks 2. Expected: after both calls the edit is still there, the second
    /// returnClicks is taken, and the bytes each call returned are the bytes of the next one. Why: the
    /// owner writes twice while the session is open, and each write moves the session on to the file the
    /// one before it left.
    @Test("rebasing twice follows both writes")
    func rebasingTwiceFollowsBothWrites() throws {
        var session = try EditFixtures.session(Self.startConfig, width: Self.editWidth)
        #expect(session.remove(Self.removedItem.id) == .applied, "the edit was applied")
        let document = Self.written()
        let first = ConfigWriteEvent(document: document, data: Self.writtenBytes, previousData: Self.entry)
        let firstBytes = session.rebase(onto: first, entryData: Self.entry)
        let updated = Self.written(returnClicks: .two)
        let writtenAgain = Data("written again".utf8)
        let second = ConfigWriteEvent(document: updated, data: writtenAgain, previousData: firstBytes)
        let secondBytes = session.rebase(onto: second, entryData: firstBytes)
        #expect(session.items == Self.remainingItems, "the edit is still there")
        #expect(session.resultingConfig.unused == [Self.removedItem], "the unused edit is still there")
        #expect(session.resultingConfig.returnClicks == .two, "the second write's returnClicks")
        #expect(session.original == second.document, "the original is the last written document")
        #expect(secondBytes == second.data, "the bytes a save checks against from now on")
    }

    /// Input: a session that removes an item and then takes a write whose document is a real config, saved
    /// with the save rule over a file that holds the same bytes. Expected: the save writes, and the bytes it
    /// writes read back as a document that holds the removed item and the main view of the write. Why:
    /// after a rebase the save checks its entry bytes against the file the owner wrote, so the draft and
    /// the new field of the file meet in one write.
    @Test("the written file holds the draft and the new field when saved")
    func theWrittenFileHoldsTheDraftAndTheNewFieldWhenSaved() throws {
        var session = try EditFixtures.session(Self.startConfig, width: Self.editWidth)
        #expect(session.remove(Self.removedItem.id) == .applied, "the edit was applied")
        let document = Self.written()
        let fileBytes = try document.encoded()
        let event = ConfigWriteEvent(document: document, data: fileBytes, previousData: Self.entry)
        let rebasedBytes = session.rebase(onto: event, entryData: Self.entry)
        let entryBytes = try #require(rebasedBytes)
        let files = FakeConfigFiles(files: [fileURL: event.data])
        let outcome = EditSave.save(
            draft: session.resultingConfig, loaded: session.original, entryData: entryBytes,
            fileURL: fileURL, access: files)
        #expect(outcome == .written, "the file still holds the bytes the session was given")
        let savedBytes = try #require(files.writes.last?.data)
        let result = ConfigParser.parse(savedBytes)
        guard case .document(let saved) = result else {
            Issue.record("expected the written file to read back with no warning, got \(result)")
            return
        }
        #expect(saved.items(for: PrebuiltGroups.functionKeys.id) == Self.remainingItems, "the edit")
        #expect(saved.unused == [Self.removedItem], "the removed item is kept")
        #expect(saved.mainView == PrebuiltGroups.mediaKeys.id, "the main view of the write")
    }
}
