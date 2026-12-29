import Foundation
import Testing

@testable import TouchbaraCore

/// Deleting a builder button: every user-built copy of the id leaves every group and
/// Hidden, and nothing else does.
@Suite("Deleting a builder button in the edit session")
struct EditSessionButtonsDeleteTests {
    private static let github = URL(string: "https://github.com")!

    private static func goButton() -> BarItem {
        BarItem(
            id: "button-go", kind: .button(.openURL(github)), title: "Go", symbol: "globe", width: .fixed(60))
    }

    /// Input: "Go" on the function-key group, on the media-keys group and in Hidden, with other buttons
    /// around it. Expected: the delete applies, no item with the id is left on any group or in Hidden, and
    /// every other item stays in order. Why: a delete takes every copy out, so no copy is left behind.
    @Test("delete takes every copy out of every group and out of Hidden")
    func deleteTakesEveryCopyOut() throws {
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("x"), Self.goButton(), EditFixtures.button("y")],
            controls: [Self.goButton(), EditFixtures.button("z")], unused: [Self.goButton()])
        var session = try EditFixtures.session(config, width: 1200)
        let outcome = session.deleteButton("button-go")
        #expect(outcome == .applied)
        let keys = try #require(session.resultingConfig.items(for: PrebuiltGroups.functionKeys.id))
        let media = try #require(session.resultingConfig.items(for: PrebuiltGroups.mediaKeys.id))
        #expect(keys.map(\.id) == ["x", "y"])
        #expect(media.map(\.id) == ["z"])
        #expect(session.resultingConfig.unused.isEmpty)
        #expect(session.isDirty)
    }

    /// Input: a delete of "button-missing", which the draft does not hold. Expected: refused as an unknown
    /// item, and the session is as it was. Why: a delete of a button that is already gone changes nothing.
    @Test("a button that is not in the draft is refused")
    func unknownButtonIsRefused() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let before = session
        let outcome = session.deleteButton("button-missing")
        #expect(outcome == .refused(.unknownItem))
        #expect(session == before)
    }

    /// Input: a spacer with the id "button-go" on the function-key group, and an editable "Go" on the
    /// media-keys group. Expected: the editable copy is removed, and the spacer with the same id stays. Why:
    /// only a user-built copy is deleted, so an item the builder may not change is never removed by an id it
    /// shares.
    @Test("a non-editable item with the same id stays")
    func nonEditableItemWithSameIDStays() throws {
        let spacer = BarItem(id: "button-go", kind: .spacer)
        let config = EditFixtures.config(functionKeys: [spacer], controls: [Self.goButton()])
        var session = try EditFixtures.session(config, width: 1200)
        let outcome = session.deleteButton("button-go")
        #expect(outcome == .applied)
        let keys = try #require(session.resultingConfig.items(for: PrebuiltGroups.functionKeys.id))
        let media = try #require(session.resultingConfig.items(for: PrebuiltGroups.mediaKeys.id))
        #expect(keys == [spacer])
        #expect(media.isEmpty)
    }

    /// Input: a delete aimed at the built-in F1 through its id. Expected: refused as an unknown item, and F1
    /// stays. Why: a built-in is never a user-built copy, so the builder cannot delete it.
    @Test("a built-in is never deleted through its id")
    func builtInIsNeverDeleted() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let before = session
        let outcome = session.deleteButton("f1")
        #expect(outcome == .refused(.unknownItem))
        #expect(session == before)
    }
}
