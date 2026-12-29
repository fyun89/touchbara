import Testing

@testable import TouchbaraCore

/// A group with the id parsed from `id` and the name `name`, holding no items.
/// A force unwrap is fine in a test: every id given here is valid by construction.
private func group(_ id: String, _ name: String) -> BarGroup {
    BarGroup(id: GroupID(id)!, name: name, items: [])
}

/// The text of `count` "a" characters, the plain shape the name length rules are tested with.
private func letters(_ count: Int) -> String {
    String(repeating: "a", count: count)
}

/// One emoji, U+1F642: a single Character that takes several UTF-16 units,
/// so it shows a limit counted in Characters is meant.
private let emoji = "\u{1F642}"

/// The naming rules for a group name: what text is kept, what a name problem says, which id a name gets.
@Suite("Group naming")
struct GroupNamingTests {
    /// Input: "  a  ". Expected: "a". Why: a name is trimmed at the edges, not inside.
    @Test("cleaned trims spaces from both ends")
    func cleanedTrimsSpacesAtBothEnds() {
        #expect(GroupNaming.cleaned("  a  ") == "a")
    }

    /// Input: "a\nb". Expected: "ab". Why: a name is one line, so a pasted line break goes.
    @Test("cleaned drops line breaks inside the text")
    func cleanedDropsLineBreaksInside() {
        #expect(GroupNaming.cleaned("a\nb") == "ab")
    }

    /// Input: "\t". Expected: "". Why: a tab is a control character, so it is dropped,
    /// and nothing is left of a name made of one alone.
    @Test("cleaned drops tabs so a lone tab is an empty name")
    func cleanedDropsTabs() {
        #expect(GroupNaming.cleaned("\t") == "")
    }

    /// Input: "a b". Expected: "a b". Why: only the edges are trimmed, so a space
    /// between two words stays and the name keeps the shape the user typed.
    @Test("cleaned keeps a space between two words")
    func cleanedKeepsInnerSpaces() {
        #expect(GroupNaming.cleaned("a b") == "a b")
    }

    /// Input: "a\u{0}b", "a\u{7}b", "a\u{b}b", "a\u{2028}b" and "a\u{2029}b", one dropped
    /// scalar between two words: three control characters, a line separator U+2028 and a paragraph
    /// separator U+2029. Expected: "ab" for each. Why: a name is one line of printable text, so a
    /// pasted soft break goes too.
    @Test("cleaned drops other control characters wherever they sit")
    func cleanedDropsControlCharacters() {
        #expect(GroupNaming.cleaned("a\u{0}b") == "ab")
        #expect(GroupNaming.cleaned("a\u{7}b") == "ab")
        #expect(GroupNaming.cleaned("a\u{b}b") == "ab")
        #expect(GroupNaming.cleaned("a\u{2028}b") == "ab")
        #expect(GroupNaming.cleaned("a\u{2029}b") == "ab")
    }

    /// Input: 24 "a" characters and no groups. Expected: nil. Why: 24 characters is the
    /// longest name a group may carry (`GroupLimits.nameLengthRange`), so it is accepted.
    @Test("a name of 24 characters is accepted")
    func nameOf24CharactersIsAccepted() {
        #expect(GroupNaming.problem(with: letters(24), in: [], renaming: nil) == nil)
    }

    /// Input: 25 "a" characters and no groups. Expected: `.tooLong`. Why: one character
    /// past the limit is too long, and the note then gives the limit.
    @Test("a name of 25 characters is too long")
    func nameOf25CharactersIsTooLong() {
        let problem = GroupNaming.problem(with: letters(25), in: [], renaming: nil)
        #expect(problem == GroupNameProblem.tooLong)
    }

    /// Input: 23 "a" characters plus one emoji, 24 Characters but more UTF-16 units.
    /// Expected: nil. Why: the limit counts Characters, so one emoji counts as one.
    @Test("an emoji counts as one character")
    func emojiCountsAsOneCharacter() {
        #expect(GroupNaming.problem(with: letters(23) + emoji, in: [], renaming: nil) == nil)
    }

    /// Input: 24 "a" characters plus one emoji, which is 25 Characters.
    /// Expected: `.tooLong`. Why: the same count of Characters decides.
    @Test("an emoji past 24 characters makes the name too long")
    func emojiPastTheLimitIsTooLong() {
        let problem = GroupNaming.problem(with: letters(24) + emoji, in: [], renaming: nil)
        #expect(problem == GroupNameProblem.tooLong)
    }

    /// Input: 24 "a" characters surrounded by spaces on both sides. Expected: nil.
    /// Why: the spaces are trimmed before the length is counted.
    @Test("the length is counted after the text is cleaned")
    func lengthIsCountedAfterCleaning() {
        let padded = "  " + letters(24) + "  "
        #expect(GroupNaming.problem(with: padded, in: [], renaming: nil) == nil)
    }

    /// Input: "", "   " and "\n\t", against no groups. Expected: `.empty` for each.
    /// Why: a group always shows a name, so text with nothing in it is refused.
    @Test("text with nothing in it is empty")
    func textWithNothingIsEmpty() {
        for raw in ["", "   ", "\n\t"] {
            let problem = GroupNaming.problem(with: raw, in: [], renaming: nil)
            #expect(problem == GroupNameProblem.empty, "\(raw)")
        }
    }

    /// Input: one group named Coding, and the text "coding". Expected: `.duplicate`.
    /// Why: two names that differ only in case read as the same name in the list.
    @Test("a name that only differs in case from another is a duplicate")
    func caseOnlyDifferenceIsDuplicate() {
        let groups = [group("coding", "Coding")]
        let problem = GroupNaming.problem(with: "coding", in: groups, renaming: nil)
        #expect(problem == GroupNameProblem.duplicate)
    }

    /// Input: one group named "Ж", and the text "ж". Expected: `.duplicate`. Why:
    /// case is folded for any script, so a Cyrillic name in another case is taken.
    @Test("a name in another case of a non-Latin letter is a duplicate")
    func nonLatinCaseDifferenceIsDuplicate() {
        let groups = [group("cyrillic", "Ж")]
        let problem = GroupNaming.problem(with: "ж", in: groups, renaming: nil)
        #expect(problem == GroupNameProblem.duplicate)
    }

    /// Input: one group named Coding, and the text "  Coding ". Expected: `.duplicate`.
    /// Why: the text is cleaned before it is compared, so padding does not free a name.
    @Test("a duplicate is found after the surrounding spaces are trimmed")
    func paddedDuplicateIsDuplicate() {
        let groups = [group("coding", "Coding")]
        let problem = GroupNaming.problem(with: "  Coding ", in: groups, renaming: nil)
        #expect(problem == GroupNameProblem.duplicate)
    }

    /// Input: the pair "Ж" and " ж ", read through `ConfigDocument.nameKey`, and the text
    /// " ж " against a group named "Ж". Expected: one key for both names, and `.duplicate`.
    /// Why: the name field compares with `ConfigDocument.nameKey`, the same function the reader keys
    /// its names with, so the field's idea of a duplicate follows the reader's key (the reader itself is
    /// pinned in ConfigDocumentAccentNameTests).
    @Test("the name field refuses a non-Latin case-only pair through the shared key")
    func fieldRefusesNonLatinCaseOnlyPairThroughTheSharedKey() {
        #expect(ConfigDocument.nameKey("Ж") == ConfigDocument.nameKey(" ж "))
        let groups = [group("cyrillic", "Ж")]
        let problem = GroupNaming.problem(with: " ж ", in: groups, renaming: nil)
        #expect(problem == GroupNameProblem.duplicate)
    }

    /// Input: one group named Coding, the text "Coding" and "coding", each with that
    /// group's id as `renaming`. Expected: nil for both. Why: a group keeps its own name.
    @Test("a group may be renamed to its own name in another case")
    func renamingToItsOwnNameIsAllowed() {
        let groups = [group("coding", "Coding")]
        #expect(GroupNaming.problem(with: "Coding", in: groups, renaming: GroupID("coding")) == nil)
        #expect(GroupNaming.problem(with: "coding", in: groups, renaming: GroupID("coding")) == nil)
    }

    /// Input: groups named Coding and Media, the text "Media", and the Coding id as
    /// `renaming`. Expected: `.duplicate`. Why: only the renamed group keeps its own name.
    @Test("renaming a group to another group's name is a duplicate")
    func renamingToAnotherGroupsNameIsDuplicate() {
        let groups = [group("coding", "Coding"), group("media-keys", "Media")]
        let problem = GroupNaming.problem(with: "Media", in: groups, renaming: GroupID("coding"))
        #expect(problem == GroupNameProblem.duplicate)
    }

    /// Input: one group named Coding, and the text "Reading" with no renaming.
    /// Expected: nil. Why: a name no other group uses is fine.
    @Test("an unused name is fine")
    func unusedNameIsFine() {
        let groups = [group("coding", "Coding")]
        #expect(GroupNaming.problem(with: "Reading", in: groups, renaming: nil) == nil)
    }

    /// Input: the text of 30 "a" characters, which is too long and also the name of the
    /// one group given. Expected: `.tooLong`, not `.duplicate`. Why: the checks run empty,
    /// then too long, then duplicate, so the first problem in that order is reported.
    @Test("a name that is both too long and taken is reported as too long")
    func tooLongIsCheckedBeforeDuplicate() {
        let longName = letters(30)
        let groups = [group("coding", longName)]
        let problem = GroupNaming.problem(with: longName, in: groups, renaming: nil)
        #expect(problem == GroupNameProblem.tooLong)
    }

    /// Input: `GroupNaming.invalidNameNote` and `GroupNaming.tooLongNote`. Expected: the
    /// sentence that asks for an unused name, and the sentence that gives the limit.
    /// Why: these are the exact words the name field shows under a refused name.
    @Test("the notes shown under a refused name are the exact sentences")
    func notesAreTheExactSentences() {
        #expect(GroupNaming.invalidNameNote == "Choose a name that no other group uses.")
        #expect(GroupNaming.tooLongNote == "Use 24 characters or fewer.")
    }

    /// Input: `GroupNaming.newGroupName`. Expected: "New Group". Why: this is the name a
    /// new group starts with, and it is the name `freshName` has to avoid.
    @Test("the name a new group starts with is New Group")
    func newGroupNameIsNewGroup() {
        #expect(GroupNaming.newGroupName == "New Group")
    }

    /// Input: no groups at all. Expected: "New Group". Why: the first new group takes the
    /// plain name, so two groups never carry the same name.
    @Test("with no groups the fresh name is New Group")
    func freshNameWithNoGroups() {
        #expect(GroupNaming.freshName(in: []) == "New Group")
    }

    /// Input: one group named New Group. Expected: "New Group 2". Why: the second group
    /// gets a number, so the list names its groups differently from the start.
    @Test("when New Group is taken the fresh name is New Group 2")
    func freshNameAfterOneTaken() {
        let groups = [group("group", "New Group")]
        #expect(GroupNaming.freshName(in: groups) == "New Group 2")
    }

    /// Input: groups named New Group and New Group 2. Expected: "New Group 3". Why: the
    /// numbering takes the first number no group uses, so a taken number is skipped.
    @Test("the fresh name skips the numbers already taken")
    func freshNameSkipsTakenNumbers() {
        let groups = [group("group", "New Group"), group("group-2", "New Group 2")]
        #expect(GroupNaming.freshName(in: groups) == "New Group 3")
    }

    /// Input: one group named "new group", in lower case. Expected: "New Group 2". Why:
    /// names are compared without case, so another spelling still blocks the plain name.
    @Test("a fresh name ignores case when a number is taken")
    func freshNameIgnoresCase() {
        let groups = [group("group", "new group")]
        #expect(GroupNaming.freshName(in: groups) == "New Group 2")
    }

    /// Input: one group named New Group 2 and no group named New Group. Expected:
    /// "New Group". Why: the first free name is the plain one, so a gap is filled.
    @Test("a gap in the numbers is filled")
    func freshNameFillsAGap() {
        let groups = [group("group-2", "New Group 2")]
        #expect(GroupNaming.freshName(in: groups) == "New Group")
    }

    /// Input: groups named New Group and New Group 3, with no group named New Group 2.
    /// Expected: "New Group 2". Why: the same rule as the gap above, at a later number.
    @Test("a later gap in the numbers is filled")
    func freshNameFillsALaterGap() {
        let groups = [group("group", "New Group"), group("group-3", "New Group 3")]
        #expect(GroupNaming.freshName(in: groups) == "New Group 2")
    }

    /// Input: the name "Coding Tools" and no id reserved. Expected: the raw value of the
    /// id, `coding-tools`. Why: an id is the name in lowercase words joined by single
    /// hyphens, the syntax a stored id and a switchGroup target follow.
    @Test("a two word name becomes two words joined by a hyphen")
    func twoWordNameBecomesHyphenatedID() {
        let made = GroupNaming.id(for: "Coding Tools", reserved: [])
        #expect(made.rawValue == "coding-tools")
    }

    /// Input: the name "Café" and no id reserved. Expected: the raw value `cafe`. Why:
    /// diacritics are folded away, since an id holds a to z and 0 to 9 only.
    @Test("an accented name folds to plain letters")
    func accentedNameFolds() {
        let made = GroupNaming.id(for: "Café", reserved: [])
        #expect(made.rawValue == "cafe")
    }

    /// Input: the name "Crème Brûlée!" and no id reserved. Expected: the raw value
    /// `creme-brulee`. Why: the accent folds, the punctuation goes, and the letters
    /// left become the words of the id.
    @Test("punctuation is dropped from an accented name")
    func punctuationIsDropped() {
        let made = GroupNaming.id(for: "Crème Brûlée!", reserved: [])
        #expect(made.rawValue == "creme-brulee")
    }

    /// Input: the name "  --a--  b  " and no id reserved. Expected: the raw value `a-b`.
    /// Why: each run of letters and digits becomes one word, so padded hyphens collapse
    /// into a single hyphen between the words.
    @Test("each run of letters and digits is one word")
    func runsAreJoinedByOneHyphen() {
        let made = GroupNaming.id(for: "  --a--  b  ", reserved: [])
        #expect(made.rawValue == "a-b")
    }

    /// Input: the names "日本", "123" and "", with no id reserved. Expected: the raw value
    /// `group` for each. Why: an id holds a to z and 0 to 9 only, so a name with no letter
    /// a to z at all falls back to the plain id `group`.
    @Test("a name with no letter a to z gets the id group")
    func nameWithoutALatinLetterIsGroup() {
        for name in ["日本", "123", ""] {
            #expect(GroupNaming.id(for: name, reserved: []).rawValue == "group", "\(name)")
        }
    }

    /// Input: the name "123 abc" and no id reserved. Expected: the raw value `123-abc`.
    /// Why: digits count for an id, so a name that mixes digits and words keeps both runs.
    @Test("digits and letters each form a word")
    func digitsAndLettersFormWords() {
        let made = GroupNaming.id(for: "123 abc", reserved: [])
        #expect(made.rawValue == "123-abc")
    }

    /// Input: the name "Coding" with `coding` reserved, then with `coding` and `coding-2`.
    /// Expected: `coding-2`, then `coding-3`. Why: a taken id gets a number, the first free
    /// one, so ids stay unique in a config.
    @Test("a taken id gets the first free number")
    func takenIDGetsANumber() {
        let base = GroupNaming.id(for: "Coding", reserved: [GroupID("coding")!])
        #expect(base.rawValue == "coding-2")
        let next = GroupNaming.id(for: "Coding", reserved: [GroupID("coding")!, GroupID("coding-2")!])
        #expect(next.rawValue == "coding-3")
    }

    /// Input: the name "Media Keys" with `media-keys` reserved by the caller. Expected:
    /// `media-keys-2`. Why: a prebuilt group holds that id, so a made name needs its own.
    @Test("an id reserved by the caller is skipped")
    func idReservedByTheCallerIsSkipped() {
        let reserved: Set<GroupID> = [GroupID("media-keys")!]
        let made = GroupNaming.id(for: "Media Keys", reserved: reserved)
        #expect(made.rawValue == "media-keys-2")
    }

    /// Input: the name "Touchbara App View" and an empty reserved set. Expected:
    /// `touchbara-app-view-2`. Why: the app view id is always reserved, even when the
    /// caller has not listed it, so a made name cannot take it.
    @Test("the app view id is always reserved")
    func appViewIsAlwaysReserved() {
        let made = GroupNaming.id(for: "Touchbara App View", reserved: [])
        #expect(made.rawValue == "touchbara-app-view-2")
    }

    /// Input: the name "Touchbara App View" with `touchbara-app-view` and
    /// `touchbara-app-view-2` reserved. Expected: `touchbara-app-view-3`. Why: the always
    /// reserved id counts as taken, so the numbering continues past it.
    @Test("the reserved app view id keeps the numbering going")
    func appViewReservedKeepsTheNumbering() {
        let reserved: Set<GroupID> = [GroupID("touchbara-app-view")!, GroupID("touchbara-app-view-2")!]
        let made = GroupNaming.id(for: "Touchbara App View", reserved: reserved)
        #expect(made.rawValue == "touchbara-app-view-3")
    }

    /// Input: the name "123", which falls back to `group`, with `group` reserved. Expected:
    /// `group-2`. Why: the fallback id is an ordinary id, so it too is skipped when taken.
    @Test("the fallback id is skipped when it is taken")
    func fallbackIDIsSkippedWhenTaken() {
        let made = GroupNaming.id(for: "123", reserved: [GroupID("group")!])
        #expect(made.rawValue == "group-2")
    }

    /// Input: the names Coding Tools, Café, Crème Brûlée!, 日本, 123 and Touchbara App View.
    /// Expected: a valid GroupID in each case. Why: an id a name produces is one by type,
    /// and a stored id and a switchGroup target share its syntax, so it must parse.
    @Test("every id a name produces is a valid GroupID")
    func everyProducedIDIsAValidGroupID() {
        let names = ["Coding Tools", "Café", "Crème Brûlée!", "日本", "123", "Touchbara App View"]
        for name in names {
            #expect(GroupID(GroupNaming.id(for: name, reserved: []).rawValue) != nil, "\(name)")
        }
    }
}
