import Testing

@testable import TouchbaraCore

/// The two shipped groups, in the order the config lists them.
private let functionKeys = PrebuiltGroups.functionKeys.id
private let mediaKeys = PrebuiltGroups.mediaKeys.id
/// A config whose function-key group holds two buttons, and whose media-key group holds the shipped
/// media items.
private let document = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
/// A draft that differs from the config's own items, so a test can tell the two apart.
private let draft = EditFixtures.fourButtonLayer()

/// The group id of `text`. A text that is not an id fails the test loudly and names it, so a typo in a
/// test id cannot pass quietly as nil.
private func groupID(_ text: String) throws -> GroupID {
    try #require(GroupID(text), "'\(text)' is not a group id")
}

/// Which items the bar shows: the draft, the group's items, or nothing. The bar and the menu ask the
/// same choice, so each case is checked here.
@Suite("What the bar shows")
struct BarContentChoiceTests {
    // Input: the bar is edited, with a draft of four buttons, while the visible group of the config
    // holds two. Expected: `.draft` with the draft's four items, and those items. Why: the bar shows the
    // draft while it is edited, so a drag shows the item's new place at once instead of the config's
    // items.
    @Test("editing shows the draft, not the items of the config")
    func editingShowsTheDraft() {
        let choice = BarContentChoice.choose(isEditing: true, draft: draft, group: functionKeys, in: document)
        #expect(choice == .draft(draft))
        #expect(choice.items == draft)
    }

    // Input: the bar is edited, and the visible group is one the config does not have. Expected:
    // `.draft` with the draft's items. Why: while editing, the choice does not read the config, so a
    // group that left the config cannot take the draft away from the bar.
    @Test("editing shows the draft even when the group is not in the config")
    func editingWinsOverAMissingGroup() throws {
        let missing = try groupID("gone")
        let choice = BarContentChoice.choose(isEditing: true, draft: draft, group: missing, in: document)
        #expect(choice == .draft(draft))
        #expect(choice.items == draft)
    }

    // Input: the bar is edited and the draft holds no item, which is what removing every item gives.
    // Expected: `.draft` with no items. Why: an empty draft shows an empty bar, and that is not the
    // missing group case.
    @Test("an empty draft is a draft of no items")
    func anEmptyDraftIsADraftOfNoItems() {
        let choice = BarContentChoice.choose(isEditing: true, draft: [], group: functionKeys, in: document)
        #expect(choice == .draft([]))
        #expect(choice.items.isEmpty)
    }

    // Input: not editing, and each of the two shipped groups of the config in turn. Expected:
    // `.groupItems` with the items of the group asked for, and those items. Why: the bar shows the items
    // of the group on screen.
    @Test("without editing, the items of the visible group are shown")
    func theItemsOfTheVisibleGroup() {
        let first = BarContentChoice.choose(isEditing: false, draft: draft, group: functionKeys, in: document)
        #expect(first == .groupItems(EditFixtures.twoButtonLayer()))
        #expect(first.items == EditFixtures.twoButtonLayer())
        let second = BarContentChoice.choose(isEditing: false, draft: draft, group: mediaKeys, in: document)
        #expect(second == .groupItems(PrebuiltGroups.mediaKeys.items))
        #expect(second.items == PrebuiltGroups.mediaKeys.items)
    }

    // Input: not editing, and a group the config does not have. Expected: `.missingGroup` naming that
    // group, and no items. Why: the bar shows no items rather than a group that is not there, and the id
    // says which one is missing so that the caller can log it.
    @Test("a group the config does not have is the missing case, and names the group")
    func aGroupTheConfigDoesNotHave() throws {
        let missing = try groupID("gone")
        let choice = BarContentChoice.choose(isEditing: false, draft: draft, group: missing, in: document)
        #expect(choice == .missingGroup(missing))
        #expect(choice.items.isEmpty)
    }

    // Input: not editing, and a group the config has that holds no item. Expected: `.groupItems` with no
    // items, and not `.missingGroup`. Why: an empty group is shown as an empty bar, while only a group
    // that left the config is the missing case.
    @Test("a group with no items is shown as no items, not as a missing group")
    func aGroupWithNoItems() {
        let empty = EditFixtures.config(functionKeys: [], controls: [])
        let choice = BarContentChoice.choose(isEditing: false, draft: draft, group: functionKeys, in: empty)
        #expect(choice == .groupItems([]))
        #expect(choice.items.isEmpty)
    }
}
