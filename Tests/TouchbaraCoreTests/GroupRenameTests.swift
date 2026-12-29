import Testing

@testable import TouchbaraCore

/// A user group with the id `id` and the name `name`, holding no item and the default icon. Every id given here is
/// valid by construction, so the force unwrap is fine in a test.
private func group(_ id: String, _ name: String) -> BarGroup {
    BarGroup(id: GroupID(id)!, name: name, items: [])
}

/// The group `coding`, which the tests rename unless they say otherwise, and the group `media`.
private let coding = GroupID("coding")!
private let media = GroupID("media")!

/// The answer to committing `text` as the name of the group `id`, the group being renamed, among `groups`.
private func answer(
    _ text: String, in groups: [BarGroup] = [], of id: GroupID = coding
) -> GroupRenameAnswer {
    GroupRename.answer(for: text, in: groups, renaming: id)
}

/// The group name field: how far it takes typing, and what committing a text answers. The name rules and both
/// sentences are read from `GroupNaming` and `GroupLimits`, so these tests never retype them.
@Suite("The group name field: its limit and what a commit answers")
struct GroupRenameTests {
    /// Input: 24 "a" characters, then 25 of them. Expected: the limit is 24, the field fits 24 and not 25. Why: the
    /// field stops at the upper limit of `GroupLimits.nameLengthRange`, which is 24 characters.
    @Test("the field takes 24 characters and no more")
    func fieldTakesTwentyFourCharacters() {
        #expect(GroupRename.maxFieldLength == 24)
        #expect(GroupRename.fits(String(repeating: "a", count: 24)))
        #expect(!GroupRename.fits(String(repeating: "a", count: 25)))
    }

    /// Input: 24 copies of the musical note emoji, which is one Character and two UTF-16 units each. Expected: the
    /// field fits them. Why: the limit counts Characters, as `GroupNaming` does; a count in UTF-16 units would stop
    /// the field at 12 of these.
    @Test("the field counts characters, so an emoji is one character")
    func fieldCountsCharactersNotUnits() {
        #expect(GroupRename.fits(String(repeating: "\u{1F3B5}", count: 24)))
    }

    /// Input: 30 "a" characters, then the text "Coding". Expected: the first is cut to its first 24 characters, and
    /// the second stays as it is. Why: a change that would pass the limit leaves the field holding at most 24.
    @Test("clipped cuts a longer text to the limit and keeps a shorter one")
    func clippedCutsToTheLimit() {
        #expect(GroupRename.clipped(String(repeating: "a", count: 30)) == String(repeating: "a", count: 24))
        #expect(GroupRename.clipped("Coding") == "Coding")
    }

    /// Input: the text "Coding", with no other group. Expected: `.commit(name: "Coding")`. Why: a plain name that no
    /// group uses is accepted as it was typed.
    @Test("a plain name that no group uses is committed as typed")
    func plainNameIsCommitted() {
        #expect(answer("Coding") == .commit(name: "Coding"))
    }

    /// Input: the text "Cod", a line break, then "ing", as a paste would leave it. Expected: `.commit(name: "Coding")`.
    /// Why: a pasted line break is dropped, so the stored name is one line.
    @Test("a pasted line break is dropped from the stored name")
    func pastedLineBreakIsDropped() {
        #expect(answer("Cod\ning") == .commit(name: "Coding"))
    }

    /// Input: the text "  Coding  " with spaces at both edges. Expected: `.commit(name: "Coding")`. Why: the stored
    /// name is trimmed the way `GroupNaming.cleaned` keeps it.
    @Test("the spaces at both edges are trimmed from the stored name")
    func edgeSpacesAreTrimmed() {
        #expect(answer("  Coding  ") == .commit(name: "Coding"))
    }

    /// Input: the text "  <line break>  ", which holds no name once the break and the spaces are dropped. Expected:
    /// `.refuse(note:)` with `GroupNaming.invalidNameNote`. Why: an empty name is refused and the field stays open
    /// with the name sentence.
    @Test("an empty name is refused with the name sentence")
    func emptyNameIsRefused() {
        #expect(answer("  \n  ") == .refuse(note: GroupNaming.invalidNameNote))
    }

    /// Input: the text "coding" while the group "Coding" is another group's name, and the group "media" is renamed.
    /// Expected: `.refuse(note:)` with `GroupNaming.invalidNameNote`. Why: a name another group uses in any case is
    /// taken, so the field stays open with the name sentence.
    @Test("a name another group uses, in any case, is refused with the name sentence")
    func takenNameIsRefused() {
        let groups = [group("coding", "Coding"), group("media", "Media")]
        #expect(answer("coding", in: groups, of: media) == .refuse(note: GroupNaming.invalidNameNote))
    }

    /// Input: the group "Coding" renamed to "Coding" again. Expected: `.commit(name: "Coding")`. Why: the group being
    /// renamed keeps its own name, so a rename to the name it already has is no clash.
    @Test("a group may keep its own name")
    func ownNameIsCommitted() {
        #expect(answer("Coding", in: [group("coding", "Coding")]) == .commit(name: "Coding"))
    }

    /// Input: 25 "a" characters. Expected: `.refuse(note:)` with `GroupNaming.tooLongNote`. Why: a name over the limit
    /// is refused with the length sentence, even though the field itself stops at the limit.
    @Test("a name over the limit is refused with the length sentence")
    func tooLongNameIsRefused() {
        #expect(answer(String(repeating: "a", count: 25)) == .refuse(note: GroupNaming.tooLongNote))
    }

    /// Input: the problems `.empty`, `.duplicate` and `.tooLong`. Expected: the name sentence for the first two and
    /// the length sentence for the third. Why: each refused name shows the sentence of its own problem.
    @Test("each problem shows its own sentence")
    func eachProblemShowsItsSentence() {
        #expect(GroupRename.note(for: .empty) == GroupNaming.invalidNameNote)
        #expect(GroupRename.note(for: .duplicate) == GroupNaming.invalidNameNote)
        #expect(GroupRename.note(for: .tooLong) == GroupNaming.tooLongNote)
    }
}
