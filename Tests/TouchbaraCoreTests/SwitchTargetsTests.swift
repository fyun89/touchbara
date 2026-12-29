import Testing

@testable import TouchbaraCore

/// The missing targets of the user-placed "go to group" buttons, in the words of `GroupTarget`.
@Suite("Missing targets of the switch buttons")
struct SwitchTargetsTests {
    /// The `coding` group, with one button.
    static let coding = BarGroup(id: GroupID("coding")!, name: "Coding", items: [EditFixtures.button("run")])
    /// The `media-keys` group, with no items.
    static let media = BarGroup(id: GroupID("media-keys")!, name: "Media Keys", items: [])
    /// Two groups, in order, for the lookups below.
    static let groups = [coding, media]
    /// The message `GroupTarget` gives for the id `gone`.
    static let gone = "This button goes to the group 'gone', which does not exist."

    /// A button that goes to the group `target`.
    static func switchButton(_ id: String, to target: String) -> BarItem {
        BarItem(id: id, kind: .button(.switchGroup(GroupID(target)!)), title: "Go")
    }

    /// Input: a switch button whose target is `coding`, which the config has. Expected: nil. Why: a button
    /// that works has no problem to report, so the menu stays free of it.
    @Test("a switch button that names a group of the config has no missing message")
    func foundTargetHasNoMessage() {
        let item = Self.switchButton("to-coding", to: "coding")
        #expect(SwitchTargets.missingMessage(for: item, in: Self.groups) == nil)
    }

    /// Input: a switch button whose target is `gone`, which no group has. Expected: the `GroupTarget`
    /// message. Why: the button does nothing, and the words say which group it could not find.
    @Test("a switch button that names no group gives the GroupTarget message")
    func missingTargetGivesTheMessage() {
        let item = Self.switchButton("to-gone", to: "gone")
        #expect(SwitchTargets.missingMessage(for: item, in: Self.groups) == Self.gone)
    }

    /// Input: a switch button whose target is the group that holds it. Expected: nil. Why: the target
    /// exists, even when pressing the button shows the group the bar is on already.
    @Test("a switch button that names its own group has no missing message")
    func ownGroupTargetHasNoMessage() {
        let item = Self.switchButton("to-coding", to: "coding")
        #expect(SwitchTargets.missingMessage(for: item, in: [Self.coding]) == nil)
    }

    /// Input: a keystroke button, a spacer and a toggle. Expected: nil for all three. Why: only a switch
    /// button can have a missing target, so no other kind of item is ever reported as a problem.
    @Test("items that are not switch buttons have no missing message")
    func otherKindsHaveNoMessage() {
        let toggle = BarItem(id: "mute", kind: .toggle(SettingID.outputMute), title: "Mute")
        let items = [EditFixtures.button("f1"), EditFixtures.spacer("gap"), toggle]
        #expect(items.allSatisfy { SwitchTargets.missingMessage(for: $0, in: Self.groups) == nil })
    }

    /// Input: two switch buttons that both name `gone`. Expected: one message. Why: the menu lists
    /// problems, and the same missing group twice would be the same problem twice.
    @Test("two buttons naming the same missing group give one message")
    func sameMissingGroupGivesOneMessage() {
        let items = [Self.switchButton("one", to: "gone"), Self.switchButton("two", to: "gone")]
        #expect(SwitchTargets.missingMessages(in: items, groups: Self.groups) == [Self.gone])
    }

    /// Input: a button for `gone`, a working button and a button for `old`. Expected: the two messages in
    /// the order of their first button, without the working one. Why: the menu shows every distinct problem
    /// once, in the order the bar holds the buttons.
    @Test("two different missing groups give two messages in bar order")
    func differentMissingGroupsGiveMessagesInOrder() {
        let items = [
            Self.switchButton("to-gone", to: "gone"), EditFixtures.button("f1"),
            Self.switchButton("to-old", to: "old"), Self.switchButton("to-gone-again", to: "gone")
        ]
        let messages = SwitchTargets.missingMessages(in: items, groups: Self.groups)
        #expect(messages == [Self.gone, "This button goes to the group 'old', which does not exist."])
    }

    /// Input: no items at all. Expected: an empty list. Why: a config with no switch button has no problem
    /// to show, and the menu must not grow an empty block for it.
    @Test("no items give no messages")
    func noItemsGiveNoMessages() {
        #expect(SwitchTargets.missingMessages(in: [], groups: Self.groups) == [])
    }

    /// Input: a switch button with no groups to look in. Expected: the message for its target. Why: a
    /// lookup on an empty config still answers, so every switch button is reported instead of quietly
    /// working.
    @Test("with no groups every switch button is missing")
    func noGroupsMakesEveryTargetMissing() {
        let item = Self.switchButton("to-coding", to: "coding")
        #expect(
            SwitchTargets.missingMessage(for: item, in: [])
                == "This button goes to the group 'coding', which does not exist.")
    }
}
