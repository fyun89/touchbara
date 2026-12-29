import Testing

@testable import TouchbaraCore

@Suite("Where a switch button goes")
struct GroupTargetTests {
    /// The `coding` group, with one button.
    static let coding = BarGroup(id: GroupID("coding")!, name: "Coding", items: [EditFixtures.button("run")])
    /// The `media-keys` group, with no items.
    static let media = BarGroup(id: GroupID("media-keys")!, name: "Media Keys", items: [])
    /// Two groups, in order, for the lookups below.
    static let groups = [coding, media]

    /// Input: the id `coding`, which is a group of the config. Expected: `.found` with that group, its items included.
    /// Why: a switch button that names a group of the config shows that group.
    @Test("a target that names a group of the config resolves to that group")
    func foundGroupResolves() {
        let target = GroupTarget.resolve(GroupID("coding")!, in: Self.groups)
        #expect(target == .found(Self.groups[0]))
    }

    /// Input: the id `gone`, which no group of the config has. Expected: `.missing` with the message "This button goes
    /// to the group 'gone', which does not exist." Why: the bar draws the button with this message, so the message
    /// names the id it could not find and says why the button does nothing.
    @Test("a target that names no group resolves to a message that names the id")
    func missingGroupNamesTheID() {
        let target = GroupTarget.resolve(GroupID("gone")!, in: Self.groups)
        #expect(target == .missing(message: "This button goes to the group 'gone', which does not exist."))
    }

    /// Input: the id `coding` with no groups at all. Expected: `.missing` with the same message for `coding`. Why: the
    /// lookup always gives an answer, even for a list with no group in it, so the bar never draws nothing.
    @Test("with no groups at all, every target is missing")
    func emptyListMissesEveryTarget() {
        let target = GroupTarget.resolve(GroupID("coding")!, in: [])
        #expect(target == .missing(message: "This button goes to the group 'coding', which does not exist."))
    }

    /// Input: a missing id of 40 characters. Expected: the message holds the whole id. Why: the echo limit is 40
    /// characters, so an id of exactly that length is not cut.
    @Test("a missing id of 40 characters is kept whole in the message")
    func fortyCharacterIDIsKeptWhole() {
        let id = String(repeating: "a", count: 40)
        let target = GroupTarget.resolve(GroupID(id)!, in: [])
        #expect(target == .missing(message: "This button goes to the group '\(id)', which does not exist."))
    }

    /// Input: a missing id of 41 characters. Expected: the message holds its first 40 characters and "..." after them.
    /// Why: a long id cannot fill the message line of the bar, so ConfigDocument.echoed cuts it.
    @Test("a missing id of 41 characters is cut to 40 characters and three dots in the message")
    func fortyOneCharacterIDIsCut() {
        let id = String(repeating: "a", count: 41)
        let cut = String(repeating: "a", count: 40) + "..."
        let target = GroupTarget.resolve(GroupID(id)!, in: [])
        #expect(target == .missing(message: "This button goes to the group '\(cut)', which does not exist."))
    }
}
