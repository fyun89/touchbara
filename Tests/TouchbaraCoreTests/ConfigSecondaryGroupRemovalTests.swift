import Foundation
import Testing

@testable import TouchbaraCore

/// A Secondary Group that names a group the config removes is dropped, as a main view that names it is. A removal
/// drops no other view, and a Secondary Group that names no removed group stays where it is. The document rule, the
/// removal of an edit session and the save of the owner take the same drop.
@Suite("A removed group's Secondary Group is dropped")
struct ConfigSecondaryGroupRemovalTests {
    /// The group the removal tests take away.
    private static let removedGroup = PrebuiltGroups.mediaKeys.id

    /// The group the removal tests keep.
    private static let keptGroup = PrebuiltGroups.functionKeys.id

    /// A group id that no group of any document below has.
    private static let danglingGroup = GroupID("ghost-group")!

    /// Three groups, a, b and c, each with one button, with the views given.
    private static func threeGroups(
        mainView: GroupID? = nil, secondary: GroupID? = nil, pins: [String: String] = [:]
    ) -> ConfigDocument {
        let groups = ["a", "b", "c"].map { name in
            BarGroup(
                id: GroupID(name)!, name: name.uppercased(), items: [EditFixtures.button("\(name)-button")])
        }
        return ConfigDocument(
            barHeight: 40, groups: groups, mainView: mainView, secondaryGroup: secondary, appMainViews: pins)
    }

    /// The config the file at `OwnerFixtures.fileURL` holds now, read back with the one reader.
    private static func savedConfig(_ files: FakeConfigFiles) throws -> ConfigDocument {
        let onDisk = try #require(files.files[OwnerFixtures.fileURL])
        return try #require(WarningFixtures.parsedFile(onDisk)).config
    }

    /// Input: a document whose Secondary Group is b, dropped for the ids [b], then for [c], then for the empty set.
    /// Expected: the Secondary Group is nil after [b], still b after [c], and the document is unchanged after the
    /// empty set. Why: a Secondary Group that names a removed group is no group of the config afterwards, any other
    /// one is left alone, and an empty set names no view.
    @Test("it clears a Secondary Group that is one of the ids and keeps any other")
    func itClearsASecondaryGroupThatIsOneOfTheIds() {
        var dropped = Self.threeGroups(secondary: GroupID("b")!)
        dropped.dropViewReferences(to: [GroupID("b")!])
        #expect(dropped.secondaryGroup == nil, "the removed group")
        var kept = Self.threeGroups(secondary: GroupID("b")!)
        kept.dropViewReferences(to: [GroupID("c")!])
        #expect(kept.secondaryGroup == GroupID("b")!, "another group")
        let before = Self.threeGroups(secondary: GroupID("b")!)
        var untouched = before
        untouched.dropViewReferences(to: [])
        #expect(untouched == before, "the empty set")
    }

    /// Input: a document with the main view a, the Secondary Group b, and the pins "com.x" to b and "com.y" to a,
    /// dropped for the ids [b]. Expected: the Secondary Group is nil, the main view is still a, and the pins are
    /// exactly "com.y" to a, with every other field as it was. Why: the removal of b drops the views that name b, and
    /// no other field of the document.
    @Test("it drops the Secondary Group and changes no other view or field")
    func itChangesNoOtherView() {
        var draft = Self.threeGroups(
            mainView: GroupID("a")!, secondary: GroupID("b")!, pins: ["com.x": "b", "com.y": "a"])
        var expected = draft
        expected.secondaryGroup = nil
        expected.appMainViews = ["com.y": "a"]
        draft.dropViewReferences(to: [GroupID("b")!])
        #expect(draft == expected)
    }

    /// Input: a document whose Secondary Group names a group no group of the config has, dropped for the ids [b].
    /// Expected: the Secondary Group still names it. Why: an id that no removal of this call took away is not one of
    /// the ids the drop removes, so a dangling value the file already held is kept, as a dangling main view is.
    @Test("a dangling Secondary Group survives the removal of another group")
    func aDanglingSecondaryGroupSurvivesAnotherRemoval() {
        var draft = Self.threeGroups(secondary: Self.danglingGroup)
        draft.dropViewReferences(to: [GroupID("b")!])
        #expect(draft.secondaryGroup == Self.danglingGroup)
    }

    /// Input: a session on a document whose Secondary Group is media-keys, which removes media-keys. Expected: the
    /// removal is applied and the draft names no Secondary Group. Why: the removal of a group drops the views that
    /// name it, the Secondary Group among them, so the draft never names a group the config no longer holds.
    @Test("removing the Secondary Group's group in a session clears it")
    func removingTheSecondaryGroupsGroupClearsIt() throws {
        var config = OwnerFixtures.baseDocument
        config.secondaryGroup = Self.removedGroup
        var session = try EditFixtures.session(config, width: OwnerFixtures.editWidth)
        let outcome = session.removeGroup(Self.removedGroup)
        #expect(outcome == .applied, "the group was removed")
        #expect(session.resultingConfig.secondaryGroup == nil, "the draft")
    }

    /// Input: the warned file, one held update that sets the Secondary Group to media-keys and the return clicks to
    /// two, a session that removes media-keys, and the save. Expected: `.written`, the file has no Secondary Group and
    /// keeps the held return clicks, and the owner holds no Secondary Group. Why: the held Secondary Group names a
    /// group the save takes away, so writing it would leave the file pointing at a group it no longer holds, as a
    /// held pin to that group is not written.
    @Test("a held Secondary Group to a removed group is not written")
    func aHeldSecondaryGroupToARemovedGroupIsNotWritten() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let held = owner.update { document in
            document.secondaryGroup = Self.removedGroup
            document.returnClicks = .two
        }
        #expect(held == .heldInMemory(.fileHasWarnings), "the changes are kept in memory")
        let parsed = try #require(WarningFixtures.parsedFile(bytes))
        var session = try EditFixtures.session(parsed.config, width: OwnerFixtures.editWidth)
        let removed = session.removeGroup(Self.removedGroup)
        #expect(removed == .applied, "the group was removed")
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .written)
        let config = try Self.savedConfig(files)
        #expect(config.secondaryGroup == nil, "the held Secondary Group is not written")
        #expect(config.returnClicks == .two, "the other held change is written")
        #expect(owner.document.secondaryGroup == nil, "the owner holds the document it wrote")
        #expect(owner.hold == nil, "a written save clears the hold")
    }

    /// Input: a clean file whose Secondary Group is media-keys and whose main view is function-keys, and a save that
    /// takes media-keys away. Expected: `.written`, the file has no Secondary Group, and it keeps the main view. Why:
    /// the file's own Secondary Group to the removed group is dropped by the save, and a view to a kept group stays.
    @Test("a Secondary Group the file already holds to the removed group is dropped by the save")
    func aFileSecondaryGroupToTheRemovedGroupIsDroppedBySave() throws {
        var document = OwnerFixtures.baseDocument
        document.secondaryGroup = Self.removedGroup
        document.mainView = Self.keptGroup
        let bytes = try OwnerFixtures.cleanFile(document)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        #expect(owner.hold == nil, "the clean file lets the owner write")
        var session = try EditFixtures.session(owner.document, width: OwnerFixtures.editWidth)
        let removed = session.removeGroup(Self.removedGroup)
        #expect(removed == .applied, "the group was removed")
        let outcome = owner.saveEdit(
            draft: session.resultingConfig, loaded: session.original, entryData: bytes,
            fileURL: OwnerFixtures.fileURL)
        #expect(outcome == .written)
        let config = try Self.savedConfig(files)
        #expect(config.secondaryGroup == nil, "the file's Secondary Group to the removed group is dropped")
        #expect(config.mainView == Self.keptGroup, "the main view to a kept group stays")
    }
}
