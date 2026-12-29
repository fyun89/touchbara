import Testing

@testable import TouchbaraCore

/// The choice that holding fn shows, `FnHoldChoice`: one group, or the next group in the list. A chosen group the bar
/// still has stays the choice. A chosen group it lacks falls back to Function Keys, and then to the next group. The
/// file text reads the word `nextGroup` as the next-group choice, and never as a group id.
@Suite("Holding fn shows a chosen group, with a fallback")
struct FnHoldChoiceTests {
    /// The two prebuilt groups the tests below name.
    private static let functionKeys = PrebuiltGroups.functionKeys.id
    private static let mediaKeys = PrebuiltGroups.mediaKeys.id

    /// A group id that no list below holds.
    private static let ghost = GroupID("ghost-group")!

    /// Input: the chosen group media-keys, and a list that holds function-keys and media-keys. Expected: media-keys
    /// stays the effective choice. Why: a chosen group the bar still has is the choice, whatever else the list holds.
    @Test("a chosen group the list holds stays the effective choice")
    func aChosenGroupTheListHoldsStaysEffective() {
        let effective = FnHoldChoice.effective(
            .group(Self.mediaKeys), in: [Self.functionKeys, Self.mediaKeys])
        #expect(effective == .group(Self.mediaKeys))
    }

    /// Input: the chosen group ghost-group, which no list holds, and a list that holds function-keys and media-keys.
    /// Expected: function-keys is the effective choice. Why: a chosen group the bar no longer has falls back to the
    /// default, Function Keys, while the bar still has that group.
    @Test("a chosen group the list lacks falls back to Function Keys")
    func aMissingChoiceFallsBackToFunctionKeys() {
        let effective = FnHoldChoice.effective(.group(Self.ghost), in: [Self.functionKeys, Self.mediaKeys])
        #expect(effective == .group(Self.functionKeys))
    }

    /// Input: the chosen group ghost-group, and a list that holds media-keys only. Expected: the next-group choice.
    /// Why: with no Function Keys either, the fallback is the next group, so holding fn shows a group the bar has.
    @Test("a missing choice with no Function Keys falls back to the next group")
    func aMissingChoiceWithoutFunctionKeysIsTheNextGroup() {
        let effective = FnHoldChoice.effective(.group(Self.ghost), in: [Self.mediaKeys])
        #expect(effective == .nextGroup)
    }

    /// Input: the next-group choice with a list of two groups, and with an empty list. Expected: the next-group choice
    /// both times. Why: the next-group choice names no group, so no list changes it.
    @Test("the next-group choice stays the next group, with any list")
    func theNextGroupChoiceStaysTheNextGroup() {
        #expect(FnHoldChoice.effective(.nextGroup, in: [Self.functionKeys, Self.mediaKeys]) == .nextGroup)
        #expect(FnHoldChoice.effective(.nextGroup, in: []) == .nextGroup)
    }

    /// Input: the chosen group media-keys with an empty list. Expected: the next-group choice.
    /// Why: with no group in the list there is no group to show, so the fallback is the next group.
    @Test("a chosen group with an empty list falls back to the next group")
    func aChosenGroupWithAnEmptyListIsTheNextGroup() {
        #expect(FnHoldChoice.effective(.group(Self.mediaKeys), in: []) == .nextGroup)
    }

    /// Input: the file text nextGroup, and the file text media-keys. Expected: the first reads as the next-group choice
    /// and the second as the chosen group media-keys. Why: nextGroup is the one text that is not a group id, and every
    /// other id the file holds is a group the file chooses.
    @Test("nextGroup reads as the next-group choice, and an id reads as a group")
    func fileTextReadsNextGroupAndIds() {
        #expect(FnHoldChoice(fileText: "nextGroup") == .nextGroup)
        #expect(FnHoldChoice(fileText: "media-keys") == .group(Self.mediaKeys))
    }

    /// Input: the file texts NextGroup, Next group and the empty text. Expected: none reads as a choice, so each gives
    /// nil. Why: the file holds exactly the word nextGroup or a group id, so a spelling or a space that is off reads as
    /// no choice, and the reader then warns and takes Function Keys.
    @Test("text that is neither nextGroup nor a group id reads as no choice")
    func otherTextReadsAsNoChoice() {
        for text in ["NextGroup", "Next group", ""] {
            #expect(FnHoldChoice(fileText: text) == nil, "\(text)")
        }
    }

    /// Input: the next-group choice and the group choice media-keys, each written as its file text and read back.
    /// Expected: each reads back as the choice it was. Why: the file text is the one form the config stores, so a round
    /// trip keeps the choice.
    @Test("the file text of each choice reads back as the same choice")
    func fileTextRoundTrips() {
        for choice in [FnHoldChoice.nextGroup, .group(Self.mediaKeys)] {
            #expect(FnHoldChoice(fileText: choice.fileText) == choice, "\(choice)")
        }
    }

    /// Input: the word nextGroup as a group id. Expected: GroupID gives nil for it. Why: the word can never be a group
    /// id, so a group cannot take a name that the file reads as the next-group choice.
    @Test("the word nextGroup is never a group id")
    func theWordNextGroupIsNeverAGroupID() {
        #expect(GroupID("nextGroup") == nil)
    }
}
