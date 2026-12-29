import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The refused group edits of the Settings > Functions tab draft: each refusal leaves the draft as it was,
/// shows its note once, and the note each reason has (`GroupRefusalNote`). The rules that refuse are Core's
/// (`EditSession+Groups`, `EditSession+GroupRemoval`); these tests check that the draft shows them. The
/// applied edits are tested in `FunctionsDraftGroupTests`.
@Suite("Functions tab draft: group refusals")
struct FunctionsDraftGroupRefusalTests {
    /// Input: the default config loaded, the function-key group renamed to "media keys", the media-keys name
    /// in another case, twice, then moved to place 9. Expected: the first refusal shows the note for a taken
    /// name and redraws once; the same refusal again redraws nothing; the move shows its own note and redraws
    /// once more; the session never changes. Why: a refused edit leaves the draft as it was, and the tab
    /// redraws for a note only when the note is new.
    @Test("a refused group edit shows its note once and a repeat of it redraws nothing")
    func aRefusedGroupEditShowsItsNoteOnce() throws {
        let (_, draft) = try GroupFixture.opened()
        let before = draft.session
        var changes = 0
        draft.onChange = { changes += 1 }
        #expect(draft.renameGroup(GroupFixture.functionKeys, to: "media keys") == false)
        #expect(draft.message == GroupRefusalNote.text(for: .nameTaken))
        #expect(changes == 1)
        #expect(draft.renameGroup(GroupFixture.functionKeys, to: "media keys") == false)
        #expect(changes == 1, "the same note again is not a change")
        #expect(draft.moveGroup(GroupFixture.functionKeys, to: 9) == false)
        #expect(draft.message == GroupRefusalNote.text(for: .invalidIndex))
        #expect(changes == 2)
        #expect(draft.session == before)
    }

    /// Input: the default config loaded, the function-key group moved to place -1 and to place 2, both off
    /// the list of two groups, then to place 1, the last place. Expected: both refusals show the note for an
    /// invalid place and leave the session as it was; the last place is applied, so the media-keys group
    /// comes first. Why: a two group list has the places 0 and 1, and a refused move reaches nothing.
    @Test("moveGroup refuses a place off the list and accepts the last place")
    func moveGroupRefusesAPlaceOffTheList() throws {
        let (_, draft) = try GroupFixture.opened()
        let before = draft.session
        #expect(draft.moveGroup(GroupFixture.functionKeys, to: -1) == false)
        #expect(draft.message == GroupRefusalNote.text(for: .invalidIndex))
        #expect(draft.moveGroup(GroupFixture.functionKeys, to: 2) == false)
        #expect(draft.session == before)
        #expect(draft.moveGroup(GroupFixture.functionKeys, to: 1))
        let ids = try #require(draft.session?.resultingConfig.groups.map(\.id))
        #expect(ids == [GroupFixture.mediaKeys, GroupFixture.functionKeys])
    }

    /// Input: a config of as many groups as the list allows, each with no item, then `addGroup()`. Expected:
    /// nil; the note for a full list, shown as one change; the draft still holds the full number of groups
    /// and is clean. Why: a config holds at most `GroupLimits.countRange` groups, so an add past the limit is
    /// refused and nothing reaches the draft.
    @Test("addGroup refuses a group past the limit with the full-list note and adds none")
    func addGroupRefusesAGroupPastTheLimit() throws {
        let limit = GroupLimits.countRange.upperBound
        let groups = try (1...limit).map { number in
            BarGroup(id: try #require(GroupID("group-\(number)")), name: "Group \(number)", items: [])
        }
        let (_, draft) = try GroupFixture.opened(ConfigDocument(groups: groups))
        var changes = 0
        draft.onChange = { changes += 1 }
        #expect(draft.addGroup() == nil)
        #expect(draft.message == GroupRefusalNote.text(for: .tooManyGroups))
        #expect(changes == 1, "the note is new, so the tab is redrawn once")
        #expect(draft.session?.resultingConfig.groups.count == limit)
        #expect(draft.isDirty == false)
    }

    /// Input: the default config loaded, then the function-key group renamed to spaces only, to one name
    /// longer than the limit, and to "MEDIA keys", the media-keys name in another case. Expected: each is
    /// refused with the note for its problem; the group keeps its name; the draft is clean. Why: a refused
    /// name is never stored, and the note tells the user which rule the name broke.
    @Test("renameGroup refuses an empty, a too long and a taken name with its note and keeps the name")
    func renameGroupRefusesTheThreeNameProblems() throws {
        let (_, draft) = try GroupFixture.opened()
        let tooLong = String(repeating: "a", count: GroupLimits.nameLengthRange.upperBound + 1)
        #expect(draft.renameGroup(GroupFixture.functionKeys, to: "   ") == false)
        #expect(draft.message == GroupRefusalNote.text(for: .nameEmpty))
        #expect(draft.renameGroup(GroupFixture.functionKeys, to: tooLong) == false)
        #expect(draft.message == GroupRefusalNote.text(for: .nameTooLong))
        #expect(draft.renameGroup(GroupFixture.functionKeys, to: "MEDIA keys") == false)
        #expect(draft.message == GroupRefusalNote.text(for: .nameTaken))
        #expect(draft.session?.resultingConfig.groups.first?.name == PrebuiltGroups.functionKeys.name)
        #expect(draft.isDirty == false)
    }

    /// Input: the default config loaded, then an icon set on a group id that the config does not hold.
    /// Expected: false, the note for an unknown group, and the draft clean. Why: an icon goes only to a group
    /// the draft holds, and a group it does not hold is refused rather than invented.
    @Test("setSymbol refuses a group the draft does not hold")
    func setSymbolRefusesAnUnknownGroup() throws {
        let (_, draft) = try GroupFixture.opened()
        let nowhere = try #require(GroupID("nowhere"))
        #expect(draft.setSymbol("terminal", of: nowhere) == false)
        #expect(draft.message == GroupRefusalNote.text(for: .unknownGroup))
        #expect(draft.isDirty == false)
    }

    /// Input: the default config loaded, then the function-key group, which the draft holds, restored; then
    /// an id that no prebuilt group has, restored. Expected: both refused with their notes, and the session
    /// as it was. Why: a restore puts back only a prebuilt group the draft does not hold, and an id with no
    /// prebuilt group has nothing to put back.
    @Test("restoreGroup refuses a group the draft holds and an id no prebuilt group has")
    func restoreGroupRefusesThePresentAndTheUnknown() throws {
        let (_, draft) = try GroupFixture.opened()
        let before = draft.session
        let coding = try #require(GroupID("coding"))
        #expect(draft.restoreGroup(GroupFixture.functionKeys) == false)
        #expect(draft.message == GroupRefusalNote.text(for: .alreadyPresent))
        #expect(draft.restoreGroup(coding) == false)
        #expect(draft.message == GroupRefusalNote.text(for: .notPrebuilt))
        #expect(draft.session == before)
    }

    /// Input: the default config loaded, the media-keys group removed, a new group renamed "media keys", then
    /// the media-keys group restored. Expected: refused, the session as it was, and a note that is not the
    /// generic name note. Why: a restored group keeps its own name, so a name another group uses refuses the
    /// restore (`EditSession.restoreGroup`, reason `nameTaken`). The generic name note is for a name the
    /// user typed, so a restore clash must not show it; the restore's own wording is not set here.
    @Test("restoreGroup refuses a prebuilt group whose name another group uses")
    func restoreGroupRefusesATakenName() throws {
        let (_, draft) = try GroupFixture.opened()
        #expect(draft.removeGroup(GroupFixture.mediaKeys))
        let added = try #require(draft.addGroup())
        #expect(draft.renameGroup(added, to: "media keys"))
        let before = draft.session
        #expect(draft.restoreGroup(GroupFixture.mediaKeys) == false)
        let note = try #require(draft.message, "a refused restore shows a note")
        let generic = GroupRefusalNote.text(for: .nameTaken)
        #expect(note != generic, "the generic name note never shows for a name the user did not type")
        #expect(draft.session == before)
    }

    /// Input: a config of one group, the function-key group, loaded; then that group removed; then a group
    /// the draft does not hold removed. Expected: the last group is refused with the note for the last group,
    /// the unknown one with the note for an unknown group, and the session is unchanged. Why: a config keeps
    /// at least one group, and a group the draft does not hold has nothing to take away.
    @Test("removeGroup refuses the last group, and a group the draft does not hold")
    func removeGroupRefusesTheLastGroupAndAnUnknownOne() throws {
        let (_, draft) = try GroupFixture.opened(ConfigDocument(groups: [PrebuiltGroups.functionKeys]))
        let before = draft.session
        #expect(draft.removeGroup(GroupFixture.functionKeys) == false)
        #expect(draft.message == GroupRefusalNote.text(for: .lastGroup))
        #expect(draft.removeGroup(GroupFixture.mediaKeys) == false)
        #expect(draft.message == GroupRefusalNote.text(for: .unknownGroup))
        #expect(draft.session == before)
    }

    /// Input: every refusal of the group operations. Expected: the empty and the taken name show
    /// `GroupNaming.invalidNameNote`, the too long name shows `GroupNaming.tooLongNote`, and every other
    /// refusal has a note that is not empty and shows neither sentence. Why: the name refusals use the
    /// sentences the name field already shows, and a refusal added later gets its note by this same rule.
    @Test("every group refusal has a note, and only the name refusals show a name sentence")
    func everyGroupRefusalHasANote() {
        #expect(GroupRefusalNote.text(for: .nameEmpty) == GroupNaming.invalidNameNote)
        #expect(GroupRefusalNote.text(for: .nameTaken) == GroupNaming.invalidNameNote)
        #expect(GroupRefusalNote.text(for: .nameTooLong) == GroupNaming.tooLongNote)
        let names: [GroupRefusal] = [.nameEmpty, .nameTaken, .nameTooLong]
        for reason in GroupRefusal.allCases where names.contains(reason) == false {
            let note = GroupRefusalNote.text(for: reason)
            #expect(note.isEmpty == false, "\(reason) has no note")
            #expect(note != GroupNaming.invalidNameNote, "\(reason) shows a name sentence")
            #expect(note != GroupNaming.tooLongNote, "\(reason) shows the length sentence")
        }
    }
}
