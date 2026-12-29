import Foundation
import Testing

@testable import TouchbaraCore

/// A group of a config file records the app whose copy it is, under the file key `app`. The
/// value is the app's bundle id, the id the app presets and the app pins use. A group with no app writes no key, and a
/// file without the key loads with no warning. These tests pin the round trip through the one reader and the one
/// writer, the edits, a rebase and a save keeping the app, and a deleted copy taking its pin with it as any deleted
/// group does.
@Suite("A group records the app whose copy it is")
struct BarGroupAppTests {
    /// The bundle id of Chrome, the app whose copy the copy group below is. It is the value the file keeps under
    /// `app`, and the id the Chrome preset is found by.
    private static let chromeBundleID = "com.google.Chrome"

    /// The id of the copy group, the group the file marks as Chrome's copy.
    private static let copyID = GroupID("chrome-copy")!

    /// The id of the plain group, which names no app.
    private static let plainID = GroupID("notes")!

    /// The copy of Chrome: two buttons, the Chrome icon and the bundle id under `app`.
    private static let copyGroup = BarGroup(
        id: copyID, name: "Chrome", symbol: "globe",
        items: [
            EditFixtures.button("back", width: 60, title: "Back"),
            EditFixtures.button("reload", width: 60, title: "Reload")
        ],
        app: chromeBundleID)

    /// An ordinary group with one button and no app.
    private static let plainGroup = BarGroup(
        id: plainID, name: "Notes", symbol: "note.text", items: [EditFixtures.button("memo", width: 60)])

    /// The document of most tests: the copy group, then the plain group.
    private static let document = ConfigDocument(groups: [copyGroup, plainGroup])

    /// The width of every edit session below, wide enough that no item is dropped.
    private static let editWidth: CGFloat = 1200

    /// The bytes the file held when a session started, and the bytes an outside write leaves in it. A rebase
    /// takes the write only when the file still holds the bytes the session started from.
    private static let entry = Data("the file when the session started".utf8)
    private static let writtenBytes = Data("written bytes".utf8)

    /// A version 2 file that names Chrome as the app of its one group, written by hand, with no items.
    private static let copyFileText = """
        {"version":2,"groups":[{"id":"chrome-copy","name":"Chrome","symbol":"globe",
        "app":"com.google.Chrome","items":[]}]}
        """

    /// A version 2 file from before the key existed: one group, with no app.
    private static let oldFileText =
        #"{"version":2,"groups":[{"id":"notes","name":"Notes","symbol":"note.text","items":[]}]}"#

    /// The document the one reader gives for `data`, or nil when the file is unusable, is in the old format or has
    /// a warning. A test that needs a clean read goes through here, so a warning fails it.
    private static func cleanRead(_ data: Data) -> ConfigDocument? {
        guard case .document(let config) = ConfigParser.parse(data) else { return nil }
        return config
    }

    /// The group with `id` in `document`, or nil when the document has no such group.
    private static func group(_ id: GroupID, in document: ConfigDocument) -> BarGroup? {
        document.groups.first { $0.id == id }
    }

    /// The group objects of the file `document` writes, each as the JSON object it is in the file.
    private static func writtenGroups(of document: ConfigDocument) throws -> [[String: Any]] {
        let data = try document.encoded()
        let object = try JSONSerialization.jsonObject(with: data)
        return try #require((object as? [String: Any])?["groups"] as? [[String: Any]])
    }

    /// An outside write of `document`: the same groups, with the bar's return seconds changed to 30.
    private static func outsideWrite(_ document: ConfigDocument) -> ConfigWriteEvent {
        var written = document
        written.returnSeconds = 30
        return ConfigWriteEvent(document: written, data: writtenBytes, previousData: entry)
    }

    /// Input: the copy group and the plain group, written by `encoded()` and read back by the one reader. Expected:
    /// the read is clean, and every group is as it was written: the copy names Chrome and the plain group names no
    /// app. Why: the file key is the only place the copy is recorded, so a write and a read must agree on it.
    @Test("a copy and a plain group read back as they were written")
    func copyAndPlainGroupsReadBackAsWritten() throws {
        let data = try Self.document.encoded()
        let read = try #require(Self.cleanRead(data))
        #expect(read.groups == Self.document.groups, "every group, its app included")
        #expect(Self.group(Self.copyID, in: read)?.app == Self.chromeBundleID, "the copy names Chrome")
        #expect(Self.group(Self.plainID, in: read)?.app == nil, "the plain group names no app")
    }

    /// Input: the copy group and the plain group, written by `encoded()`. Expected: the plain group's object in the
    /// file has no `app` key at all, not even a null one, and the copy's object holds the bundle id under `app`. Why:
    /// a group with no app is written as an older build wrote it, so an existing file does not change on its next save.
    @Test("a group with no app writes no app key, not even null")
    func aGroupWithNoAppWritesNoAppKey() throws {
        let groups = try Self.writtenGroups(of: Self.document)
        try #require(groups.count == 2, "both groups are written")
        #expect(groups[0]["app"] as? String == Self.chromeBundleID, "the copy writes its app")
        #expect(!groups[1].keys.contains("app"), "the plain group writes no app key")
    }

    /// Input: a version 2 file whose one group names Chrome under `app`, written by hand. Expected: the file reads as
    /// usable with no warning, and the group keeps the app. Why: `app` is a key the reader knows, so it names nothing
    /// and the copy loads without a notice.
    @Test("a file that names an app for a group reads with no warning")
    func aFileNamingAnAppReadsWithNoWarning() throws {
        let read = try #require(Self.cleanRead(Data(Self.copyFileText.utf8)))
        #expect(Self.group(Self.copyID, in: read)?.app == Self.chromeBundleID, "the copy keeps its app")
    }

    /// Input: a version 2 file from before the key existed, with one group and no app. Expected: the file reads as
    /// usable with no warning, and its group is the group it was, with no app. Why: a config the user already has
    /// loads unchanged, since no existing file names `app`.
    @Test("a file without the app key loads unchanged with no warning")
    func aFileWithoutTheAppKeyLoadsUnchanged() throws {
        let read = try #require(Self.cleanRead(Data(Self.oldFileText.utf8)))
        let expected = BarGroup(id: Self.plainID, name: "Notes", symbol: "note.text", items: [])
        #expect(read.groups == [expected], "the group is the one the file gives, with no app")
    }

    /// Input: a version 2 file whose group gives `app` as a number, not as text. Expected: the file is unusable. Why:
    /// a group's fields are read as written, so a bad app is refused as a bad symbol is, and the file is left
    /// untouched rather than read with a guessed app.
    @Test("an app that is not text makes the file unusable, as a symbol that is not text does")
    func anAppThatIsNotTextMakesTheFileUnusable() {
        let json = #"{"version":2,"groups":[{"id":"notes","name":"Notes","app":5,"items":[]}]}"#
        #expect(WarningFixtures.isUnusable(json), "a file with a numeric app is unusable")
    }

    /// Input: a session on the copy group, which is renamed to "Chrome Tabs". Expected: the group has the new name and
    /// keeps its id, its icon, its items and its app. Why: a rename is one field of one group, so the copy stays
    /// Chrome's copy under its new name.
    @Test("renaming a copy keeps its app")
    func renamingACopyKeepsItsApp() throws {
        var session = try EditFixtures.session(Self.document, layer: Self.copyID, width: Self.editWidth)
        let outcome = session.renameGroup(Self.copyID, to: "Chrome Tabs")
        #expect(outcome == .applied, "the rename is applied")
        let renamed = try #require(Self.group(Self.copyID, in: session.resultingConfig))
        #expect(renamed.name == "Chrome Tabs", "the new name")
        #expect(renamed.symbol == "globe", "the icon")
        #expect(renamed.items == Self.copyGroup.items, "the items")
        #expect(renamed.app == Self.chromeBundleID, "the app")
    }

    /// Input: a session on the copy group, which is given the icon "globe.americas". Expected: the group has the new
    /// icon and keeps its id, its name, its items and its app. Why: an icon is one field of one group, so the app
    /// passes through it.
    @Test("giving a copy another icon keeps its app")
    func givingACopyAnotherIconKeepsItsApp() throws {
        var session = try EditFixtures.session(Self.document, layer: Self.copyID, width: Self.editWidth)
        let outcome = session.setSymbol("globe.americas", of: Self.copyID)
        #expect(outcome == .applied, "the icon is applied")
        let changed = try #require(Self.group(Self.copyID, in: session.resultingConfig))
        #expect(changed.symbol == "globe.americas", "the new icon")
        #expect(changed.name == "Chrome", "the name")
        #expect(changed.items == Self.copyGroup.items, "the items")
        #expect(changed.app == Self.chromeBundleID, "the app")
    }

    /// Input: a session on the copy group, which is moved to the last place of the two groups. Expected: the plain
    /// group comes first, the copy is last, and the copy keeps its app. Why: a move carries the whole group, so its
    /// app moves with it.
    @Test("moving a copy keeps its app")
    func movingACopyKeepsItsApp() throws {
        var session = try EditFixtures.session(Self.document, layer: Self.copyID, width: Self.editWidth)
        let outcome = session.moveGroup(Self.copyID, to: 1)
        #expect(outcome == .applied, "the move is applied")
        let order: [GroupID] = session.resultingConfig.groups.map { $0.id }
        #expect(order == [Self.plainID, Self.copyID], "the copy is last")
        #expect(Self.group(Self.copyID, in: session.resultingConfig)?.app == Self.chromeBundleID, "the app")
    }

    /// Input: the document, with the copy group given one new button by `setItems`. Expected: the copy holds that
    /// button and keeps its name, its icon and its app. Why: setting the items is one field of one group, so the app
    /// passes through it.
    @Test("setting the items of a copy keeps its app")
    func settingTheItemsOfACopyKeepsItsApp() throws {
        var document = Self.document
        let forward = EditFixtures.button("forward", width: 60, title: "Forward")
        document.setItems([forward], for: Self.copyID)
        let copy = try #require(Self.group(Self.copyID, in: document))
        #expect(copy.items == [forward], "the new items")
        #expect(copy.name == "Chrome", "the name")
        #expect(copy.symbol == "globe", "the icon")
        #expect(copy.app == Self.chromeBundleID, "the app")
    }

    /// Input: a session on the copy group that changes nothing, and an outside write that changes only the bar's
    /// return seconds and keeps the groups the file holds. Expected: the session takes the written document, and the
    /// copy still names Chrome. Why: a rebase takes the file's groups when the session did not change them, so the
    /// copy's app comes from the file.
    @Test("a rebase on an outside write keeps the copy's app")
    func aRebaseOnAnOutsideWriteKeepsTheCopysApp() throws {
        var session = try EditFixtures.session(Self.document, layer: Self.copyID, width: Self.editWidth)
        let event = Self.outsideWrite(Self.document)
        session.rebase(onto: event, entryData: Self.entry)
        #expect(session.resultingConfig == event.document, "the session takes the written document")
        let copy = Self.group(Self.copyID, in: session.resultingConfig)
        #expect(copy?.app == Self.chromeBundleID, "the copy names Chrome")
    }

    /// Input: a session that renames the plain group to "Scratch", and then an outside write that changes only the
    /// return seconds. Expected: the draft keeps the renamed plain group, and the copy in it keeps Chrome. Why: when
    /// the session changed the groups, its own groups are kept whole, so the copy's app is already in the draft.
    @Test("a rebase after an edit of another group keeps the copy's app")
    func aRebaseAfterAnEditOfAnotherGroupKeepsTheCopysApp() throws {
        var session = try EditFixtures.session(Self.document, layer: Self.copyID, width: Self.editWidth)
        let outcome = session.renameGroup(Self.plainID, to: "Scratch")
        #expect(outcome == .applied, "the rename is applied")
        session.rebase(onto: Self.outsideWrite(Self.document), entryData: Self.entry)
        let plain = Self.group(Self.plainID, in: session.resultingConfig)
        #expect(plain?.name == "Scratch", "the rename is kept")
        let copy = Self.group(Self.copyID, in: session.resultingConfig)
        #expect(copy?.app == Self.chromeBundleID, "the copy names Chrome")
    }

    /// Input: a file that holds the copy and the plain group, loaded by the config owner, and a session on the copy
    /// that renames it, saved through the owner. Expected: the save is written, and the file it leaves reads cleanly
    /// with the rename in it and the copy still naming Chrome. Why: a save writes the draft through the one writer, so
    /// the app has to reach the file.
    @Test("saving a renamed copy writes its app to the file")
    func savingARenamedCopyWritesItsAppToTheFile() throws {
        let bytes = try Self.document.encoded()
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        var session = try EditFixtures.session(Self.document, layer: Self.copyID, width: Self.editWidth)
        let outcome = session.renameGroup(Self.copyID, to: "Chrome Tabs")
        #expect(outcome == .applied, "the rename is applied")
        let saved = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(saved == .written, "the save is written")
        let written = try #require(files.files[OwnerFixtures.fileURL])
        let read = try #require(Self.cleanRead(written))
        #expect(Self.group(Self.copyID, in: read)?.name == "Chrome Tabs", "the rename is in the file")
        #expect(Self.group(Self.copyID, in: read)?.app == Self.chromeBundleID, "the copy still names Chrome")
    }

    /// Input: the copy and the plain group, with the app pins of Chrome to the copy and of Safari to the plain group,
    /// and a session that removes the copy. Expected: the copy is gone, Chrome's pin leaves the document, and Safari's
    /// pin stays. Why: a removed group takes the views that name it with it, as every removed group does today, so no
    /// pin is left naming a group the file no longer holds.
    @Test("deleting a copy drops its app pin, as deleting any group does")
    func deletingACopyDropsItsPin() throws {
        var config = Self.document
        config.appMainViews = [
            "com.google.Chrome": Self.copyID.rawValue, "com.apple.Safari": Self.plainID.rawValue
        ]
        var session = try EditFixtures.session(config, layer: Self.copyID, width: Self.editWidth)
        let outcome = session.removeGroup(Self.copyID)
        #expect(outcome == .applied, "the removal is applied")
        #expect(Self.group(Self.copyID, in: session.resultingConfig) == nil, "the copy is gone")
        let pins = session.resultingConfig.appMainViews
        #expect(pins == ["com.apple.Safari": Self.plainID.rawValue], "only Chrome's pin is dropped")
    }

    /// Input: the copy and the plain group, with one group added in the editor. Expected: the added group names no
    /// app. Why: a new group is an ordinary group, so it must never be taken for the copy of an app.
    @Test("a group added in the editor names no app")
    func aGroupAddedInTheEditorNamesNoApp() throws {
        var session = try EditFixtures.session(Self.document, layer: Self.copyID, width: Self.editWidth)
        let outcome = session.addGroup()
        guard case .added(let id) = outcome else {
            Issue.record("the group was not added: \(outcome)")
            return
        }
        #expect(Self.group(id, in: session.resultingConfig)?.app == nil, "the new group names no app")
    }
}
