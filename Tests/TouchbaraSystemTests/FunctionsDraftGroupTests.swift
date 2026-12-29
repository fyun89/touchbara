import CoreGraphics
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The shared fixtures of the group draft tests: the config file and the draft over it, the write of another
/// hand, and an in-memory config file that a test may change behind the draft.
enum GroupFixture {
    /// The config file of these tests, a path the in-memory fake holds. No test writes it to disk.
    static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")
    /// Where the save rule puts the draft beside the config file when the file changed behind the tab.
    static let draftFile = URL(fileURLWithPath: "/Support/Touchbara/config.draft.json")
    /// The bar width the group tests load at, the width of the other draft tests.
    static let wideBar: CGFloat = 1200
    /// The ids of the two prebuilt groups, which the default config holds in this order.
    static let functionKeys = PrebuiltGroups.functionKeys.id
    static let mediaKeys = PrebuiltGroups.mediaKeys.id

    /// The draft over `files`, with a config owner that reads and writes the same fake file, as the app
    /// builds both.
    static func makeDraft(_ files: GroupDraftFiles) -> FunctionsDraft {
        let owner = ConfigOwner(
            startup: ConfigStartup(config: .defaults, message: nil, note: nil, access: .open),
            configURL: file, locate: { $0 }, access: files)
        return FunctionsDraft(fileURL: file, access: files, owner: owner)
    }

    /// A draft that loaded `document` from the fake file on its first group, with no message and no problem.
    /// Every group test starts here, so an edit is never read against a draft that was made by hand.
    static func opened(
        _ document: ConfigDocument = .defaults
    ) throws -> (files: GroupDraftFiles, draft: FunctionsDraft) {
        let files = GroupDraftFiles(files: [file: try document.encoded()])
        let draft = makeDraft(files)
        #expect(draft.load(layer: nil, barWidth: wideBar), "the tab reads the file it was given")
        return (files: files, draft: draft)
    }

    /// Another hand's write: the defaults with the return clicks at two, a usable config whose bytes differ.
    static func foreignDocument() -> ConfigDocument {
        var document = ConfigDocument.defaults
        document.returnClicks = .two
        return document
    }
}

/// An in-memory config file for the group tests: the bytes of each path, and every write asked for, in order.
final class GroupDraftFiles: ConfigFileAccess, @unchecked Sendable {
    private var files: [URL: Data]
    private(set) var writes: [URL] = []

    init(files: [URL: Data] = [:]) {
        self.files = files
    }

    func read(_ url: URL) throws -> Data? {
        files[url]
    }

    func write(_ data: Data, to url: URL) throws {
        writes.append(url)
        files[url] = data
    }

    func bytes(at url: URL) -> Data? {
        files[url]
    }

    func names() -> [String] {
        writes.map(\.lastPathComponent)
    }

    /// Puts the bytes another hand wrote at `url`, without counting it as a write of the tab.
    func replace(_ data: Data, at url: URL) {
        files[url] = data
    }
}

/// The group operations of the Settings > Functions tab draft that apply, and the state each leaves: add,
/// rename, icon, move, remove, restore, the clear of a user group, Save and Revert. The rules stay in Core
/// (`EditSession+Groups`, `EditSession+GroupRemoval`); these tests cover the wiring. The refused edits are
/// tested in `FunctionsDraftGroupRefusalTests`.
@Suite("Functions tab draft: group edits")
struct FunctionsDraftGroupTests {
    /// Input: the default config loaded, a refused rename to an empty name, an applied icon change, a refused
    /// move to place 9 and an applied add. Expected: each refusal shows its note and redraws once; each
    /// applied edit clears the note and redraws once more. Why: an applied edit has nothing to say, so the
    /// tab redraws once per change only.
    @Test("an applied group edit clears the message and redraws the tab once")
    func anAppliedGroupEditClearsTheMessageAndRedrawsOnce() throws {
        let (_, draft) = try GroupFixture.opened()
        var changes = 0
        draft.onChange = { changes += 1 }
        #expect(draft.renameGroup(GroupFixture.functionKeys, to: "") == false)
        #expect(changes == 1, "a refusal with a new note is one change")
        #expect(draft.setSymbol("terminal", of: GroupFixture.functionKeys))
        #expect(draft.message == nil, "an applied edit clears the note of the refusal before it")
        #expect(changes == 2)
        #expect(draft.moveGroup(GroupFixture.functionKeys, to: 9) == false)
        #expect(changes == 3)
        #expect(draft.addGroup() != nil)
        #expect(draft.message == nil)
        #expect(changes == 4)
    }

    /// Input: a draft that never loaded, asked for each group edit, and a draft whose file cannot be used,
    /// asked to add. Expected: every edit returns nil or false, `onChange` never runs, nothing is written,
    /// and the problem of the unusable file stays. Why: with nothing loaded a group edit has nothing to
    /// change, so it says nothing happened.
    @Test("with no session every group edit does nothing and the tab is not redrawn")
    func withoutASessionNoGroupEditHappens() throws {
        let files = GroupDraftFiles(files: [GroupFixture.file: try ConfigDocument.defaults.encoded()])
        let fresh = GroupFixture.makeDraft(files)
        var changes = 0
        fresh.onChange = { changes += 1 }
        #expect(fresh.addGroup() == nil)
        #expect(fresh.renameGroup(GroupFixture.functionKeys, to: "Keys") == false)
        #expect(fresh.setSymbol("terminal", of: GroupFixture.functionKeys) == false)
        #expect(fresh.moveGroup(GroupFixture.functionKeys, to: 0) == false)
        #expect(fresh.removeGroup(GroupFixture.mediaKeys) == false)
        #expect(fresh.restoreGroup(GroupFixture.mediaKeys) == false)
        #expect(changes == 0, "nothing loaded, so nothing changed and the tab is not redrawn")
        #expect(fresh.session == nil)
        #expect(fresh.message == nil)
        #expect(files.writes.isEmpty)

        let broken = GroupDraftFiles(files: [GroupFixture.file: Data("not json".utf8)])
        let unusable = GroupFixture.makeDraft(broken)
        #expect(unusable.load(layer: nil, barWidth: GroupFixture.wideBar) == false)
        #expect(unusable.addGroup() == nil)
        #expect(unusable.problem != nil, "a group edit does not clear the reason the file cannot be used")
    }

    /// Input: the default config loaded, a group added, the media-keys group removed, then `revert()`.
    /// Expected: the draft is clean, its groups are the two of the file in order, and the shown group is the
    /// function-key group, the first group of the file, since the added group is not in the file. Why: Revert
    /// reads the file again, and a group that was never saved is not in it, so the tab lands on a group the
    /// file holds.
    @Test("revert undoes an added and a removed group and lands on a group the file holds")
    func revertUndoesAddAndRemoveAndLandsOnAGroupTheFileHolds() throws {
        let (_, draft) = try GroupFixture.opened()
        #expect(draft.addGroup() != nil)
        #expect(draft.removeGroup(GroupFixture.mediaKeys))
        #expect(draft.isDirty)
        draft.revert()
        let groups = try #require(draft.session?.resultingConfig.groups)
        #expect(groups == ConfigDocument.defaults.groups)
        #expect(draft.isDirty == false, "the file is read again, so nothing is a change")
        #expect(draft.shownGroup == GroupFixture.functionKeys)
    }

    /// Input: the default config loaded, a group added and shown, then that group removed again. Expected:
    /// the draft is clean at once, since the added group left nothing behind, and the media-keys group, the
    /// last one, is shown; a revert keeps it shown. Why: removing the shown group hands the tab to a group
    /// the draft holds, and a revert keeps that group, so the tab never lands on a group that is not there.
    @Test("a removed shown group hands the tab to a group the draft holds, and revert keeps it")
    func aRemovedShownGroupHandsTheTabToAnotherGroup() throws {
        let (_, draft) = try GroupFixture.opened()
        let added = try #require(draft.addGroup())
        #expect(draft.removeGroup(added))
        #expect(draft.isDirty == false)
        #expect(draft.shownGroup == GroupFixture.mediaKeys)
        draft.revert()
        #expect(draft.shownGroup == GroupFixture.mediaKeys)
        #expect(draft.isDirty == false)
    }

    /// Input: the default config loaded, a group added, renamed "Coding" and given the icon "terminal", then
    /// saved. A second draft loads the file. Expected: the save is `.written` and the first draft is clean;
    /// the second draft holds the three groups in order, the added one named "Coding" with the icon
    /// "terminal" under the same id. Why: the groups reach config.json through the tab's save rule, so a
    /// reload shows what was saved.
    @Test("save then reload keeps the groups")
    func saveThenReloadKeepsTheGroups() throws {
        let (files, draft) = try GroupFixture.opened()
        let added = try #require(draft.addGroup())
        #expect(draft.renameGroup(added, to: "Coding"))
        #expect(draft.setSymbol("terminal", of: added))
        #expect(draft.save() == .written)
        #expect(draft.isDirty == false)

        let reloaded = GroupFixture.makeDraft(files)
        #expect(reloaded.load(layer: nil, barWidth: GroupFixture.wideBar))
        let groups = try #require(reloaded.session?.original.groups)
        #expect(groups.map(\.id) == [GroupFixture.functionKeys, GroupFixture.mediaKeys, added])
        #expect(groups.last?.name == "Coding")
        #expect(groups.last?.symbol == "terminal")
    }

    /// Input: the default config loaded, a group added, then another hand wrote a different config into
    /// config.json and `save()` runs. Expected: `.draftWritten(.fileChanged, draft:)` naming
    /// config.draft.json; config.json keeps the other hand's bytes; only the draft is written, with no
    /// backup; the draft file holds the three groups; and the draft stays dirty. Why: a change another hand
    /// made is never written over, so the groups go beside the file.
    @Test("a file another hand changed sends the groups beside it and keeps the draft dirty")
    func aFileAnotherHandChangedSendsTheGroupsBesideIt() throws {
        let (files, draft) = try GroupFixture.opened()
        let foreign = try GroupFixture.foreignDocument().encoded()
        #expect(draft.addGroup() != nil)
        files.replace(foreign, at: GroupFixture.file)
        let saved = draft.save()
        #expect(saved == .draftWritten(.fileChanged, draft: GroupFixture.draftFile))
        #expect(files.bytes(at: GroupFixture.file) == foreign)
        #expect(files.names() == ["config.draft.json"], "only the draft is written, with no backup")
        #expect(draft.isDirty)
        let beside = try #require(files.bytes(at: GroupFixture.draftFile))
        guard case .document(let config) = ConfigParser.parse(beside) else {
            Issue.record("the draft file beside config.json does not read as a config")
            return
        }
        #expect(config.groups.count == 3)
        let message = try #require(draft.message)
        #expect(message.contains("config.draft.json"))
    }

    /// Input: the default config loaded, then `addGroup()` twice. Expected: the first add is "New Group" with
    /// the id `new-group`, shown, empty and with the default icon, and nothing is written; the second is "New
    /// Group 2" with the id `new-group-2`. Why: a new group starts empty and selected, and each takes a name
    /// and an id that no other group holds, while the edit stays in the draft until Save.
    @Test("addGroup appends an empty New Group, shows it, and gives the next one a free name and id")
    func addGroupAppendsAnEmptyGroupAndShowsIt() throws {
        let (files, draft) = try GroupFixture.opened()
        let first = try #require(draft.addGroup())
        #expect(first == GroupID("new-group"))
        let added = try #require(draft.session?.resultingConfig.groups.last)
        #expect(added.name == GroupNaming.newGroupName)
        #expect(added.symbol == BarGroup.defaultSymbol)
        #expect(added.items.isEmpty)
        #expect(draft.shownGroup == first)
        #expect(files.writes.isEmpty, "nothing reaches config.json until Save")
        let second = try #require(draft.addGroup())
        #expect(second == GroupID("new-group-2"))
        let names = try #require(draft.session?.resultingConfig.groups.map(\.name))
        let expected = ConfigDocument.defaults.groups.map(\.name) + [GroupNaming.newGroupName, "New Group 2"]
        #expect(names == expected)
    }

    /// Input: a config of one group fewer than the list allows, each with no item, then `addGroup()`.
    /// Expected: a new id, and the list holds the most groups it allows, with no note. Why: the limit is
    /// the most a config may hold, so the add reaching it is applied; the refusal is past it.
    @Test("addGroup at one place under the limit is applied, and the list reaches the limit")
    func addGroupReachesTheLimit() throws {
        let limit = GroupLimits.countRange.upperBound
        let groups = try (1..<limit).map { number in
            BarGroup(id: try #require(GroupID("group-\(number)")), name: "Group \(number)", items: [])
        }
        let (_, draft) = try GroupFixture.opened(ConfigDocument(groups: groups))
        #expect(draft.addGroup() != nil)
        #expect(draft.session?.resultingConfig.groups.count == limit)
        #expect(draft.message == nil)
    }

    /// Input: the default config loaded, the function-key group renamed to "  Keys" followed by a line break
    /// and a space, then to "keys", its own name in another case. Expected: both are applied; the first
    /// stores "Keys", cleaned of the edges and the break; the second stores "keys"; the group keeps its id
    /// and icon and its items throughout. Why: a rename changes one field of one group, and a group may keep
    /// its own name in another case.
    @Test("renameGroup stores the cleaned name, keeps the id and items, and allows the group's own name")
    func renameGroupKeepsTheIdAndTheItems() throws {
        let (_, draft) = try GroupFixture.opened()
        #expect(draft.renameGroup(GroupFixture.functionKeys, to: "  Keys\n "))
        let group = try #require(draft.session?.resultingConfig.groups.first)
        #expect(group.name == "Keys")
        #expect(group.id == GroupFixture.functionKeys)
        #expect(group.symbol == PrebuiltGroups.functionKeys.symbol)
        #expect(group.items == PrebuiltGroups.functionKeys.items)
        #expect(draft.renameGroup(GroupFixture.functionKeys, to: "keys"))
        #expect(draft.session?.resultingConfig.groups.first?.name == "keys")
    }

    /// Input: the default config loaded, then the function-key group renamed to a name of the longest length
    /// `GroupLimits.nameLengthRange` allows. Expected: applied, the group holds it, and no note stands.
    /// Why: the longest name is accepted, so the limit is inclusive; one more character is refused in
    /// `renameGroupRefusesTheThreeNameProblems`.
    @Test("renameGroup accepts a name of the longest length the list allows")
    func renameGroupAcceptsTheLongestName() throws {
        let longest = String(repeating: "a", count: GroupLimits.nameLengthRange.upperBound)
        let (_, draft) = try GroupFixture.opened()
        #expect(draft.renameGroup(GroupFixture.functionKeys, to: longest))
        #expect(draft.session?.resultingConfig.groups.first?.name == longest)
        #expect(draft.message == nil)
    }

    /// Input: the default config loaded, then the function-key group given the icon "terminal". Expected:
    /// applied, and only the icon changes: the id, name and items are as they were, and the draft is dirty.
    /// Why: an icon is one field of one group, so changing it changes nothing else in the draft.
    @Test("setSymbol changes only the icon of the group")
    func setSymbolChangesOnlyTheIcon() throws {
        let (_, draft) = try GroupFixture.opened()
        #expect(draft.setSymbol("terminal", of: GroupFixture.functionKeys))
        let group = try #require(draft.session?.resultingConfig.groups.first)
        #expect(group.symbol == "terminal")
        #expect(group.id == GroupFixture.functionKeys)
        #expect(group.name == PrebuiltGroups.functionKeys.name)
        #expect(group.items == PrebuiltGroups.functionKeys.items)
        #expect(draft.isDirty)
    }

    /// Input: the default config loaded and the function-key group shown, then the media-keys group moved to
    /// place 0. Expected: applied; the list is the media-keys group and then the function-key group; and the
    /// tab still shows the function-key group. Why: the list order is the order of the cycle and the menu,
    /// and a move never changes what the tab shows.
    @Test("moveGroup puts the group at the place and leaves the shown group alone")
    func moveGroupPutsTheGroupAtThePlace() throws {
        let (_, draft) = try GroupFixture.opened()
        #expect(draft.moveGroup(GroupFixture.mediaKeys, to: 0))
        let ids = try #require(draft.session?.resultingConfig.groups.map(\.id))
        #expect(ids == [GroupFixture.mediaKeys, GroupFixture.functionKeys])
        #expect(
            draft.shownGroup == GroupFixture.functionKeys, "a move never changes which group the tab shows")
        #expect(draft.isDirty)
    }

    /// Input: the default config loaded with the function-key group shown, then that group removed. Expected:
    /// applied; the draft holds the media-keys group alone; the tab shows it, now in the first place; no
    /// message stands. Why: removing the shown group hands the tab to the group that takes its place, so the
    /// tab never shows a group the draft no longer holds.
    @Test("removeGroup takes the group away and shows the group that takes its place")
    func removeGroupTakesTheGroupAwayAndShowsAnotherOne() throws {
        let (_, draft) = try GroupFixture.opened()
        #expect(draft.shownGroup == GroupFixture.functionKeys)
        #expect(draft.removeGroup(GroupFixture.functionKeys))
        let ids = try #require(draft.session?.resultingConfig.groups.map(\.id))
        #expect(ids == [GroupFixture.mediaKeys])
        #expect(draft.shownGroup == GroupFixture.mediaKeys)
        #expect(draft.message == nil)
    }

    /// Input: the default config loaded, the media-keys group removed, then restored. Expected: applied; the
    /// draft holds the two groups of the default config in order, the restored one as it ships; the tab shows
    /// it; and the draft is clean. Why: a restore puts the prebuilt group back whole and at the end, so a
    /// removed group returns without a Save.
    @Test("restoreGroup puts a removed prebuilt group back whole, at the end, and shows it")
    func restoreGroupPutsARemovedPrebuiltGroupBack() throws {
        let (_, draft) = try GroupFixture.opened()
        #expect(draft.removeGroup(GroupFixture.mediaKeys))
        #expect(draft.restoreGroup(GroupFixture.mediaKeys))
        let groups = try #require(draft.session?.resultingConfig.groups)
        #expect(groups == ConfigDocument.defaults.groups)
        #expect(draft.shownGroup == GroupFixture.mediaKeys)
        #expect(draft.isDirty == false)
    }

    /// Input: a config whose second group, "Coding", holds one custom button, with the coding group shown,
    /// then `resetGroup()`. Expected: true; the group holds no item; the custom button waits in `unused`,
    /// where Hidden offers it; the function-key group is unchanged; and the tab is redrawn once with no
    /// message. Why: Reset on a user group clears it instead of refusing it (`EditSession.resetOrClear`), and
    /// keeps the custom button so it can come back.
    @Test("resetGroup clears a user group and keeps its custom button for Hidden")
    func resetGroupClearsAUserGroup() throws {
        let custom = BarItem(id: "mine", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Mine")
        let codingID = try #require(GroupID("coding"))
        let coding = BarGroup(id: codingID, name: "Coding", items: [custom])
        let (_, draft) = try GroupFixture.opened(
            ConfigDocument(groups: [PrebuiltGroups.functionKeys, coding]))
        #expect(draft.showGroup(codingID))
        var changes = 0
        draft.onChange = { changes += 1 }
        #expect(draft.resetGroup(), "a user group is cleared rather than refused")
        let session = try #require(draft.session)
        #expect(session.items.isEmpty)
        #expect(session.resultingConfig.unused == [custom], "the custom button waits in Hidden")
        #expect(
            session.resultingConfig.items(for: GroupFixture.functionKeys) == PrebuiltGroups.functionKeys.items
        )
        #expect(draft.message == nil)
        #expect(changes == 1)
    }

    /// Input: the default config loaded, the function-key group given a custom button after its defaults,
    /// then `resetGroup()`. Expected: true; the group holds its prebuilt items again; and the custom button
    /// waits in `unused`. Why: a prebuilt group is reset to its defaults rather than cleared, so Reset keeps
    /// its meaning for prebuilt groups.
    @Test("resetGroup on a prebuilt group restores its defaults and keeps the custom button")
    func resetGroupOnAPrebuiltGroupRestoresItsDefaults() throws {
        let custom = BarItem(id: "mine", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Mine")
        let group = PrebuiltGroups.functionKeys
        let own = BarGroup(
            id: group.id, name: group.name, symbol: group.symbol, items: group.items + [custom])
        let (_, draft) = try GroupFixture.opened(ConfigDocument(groups: [own, PrebuiltGroups.mediaKeys]))
        #expect(draft.resetGroup())
        #expect(draft.session?.resultingConfig.items(for: GroupFixture.functionKeys) == group.items)
        #expect(draft.session?.resultingConfig.unused == [custom])
        #expect(draft.message == nil)
    }
}
