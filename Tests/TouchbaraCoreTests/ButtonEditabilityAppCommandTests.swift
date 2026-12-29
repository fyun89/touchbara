import Foundation
import Testing

@testable import TouchbaraCore

/// The builder never changes a button that runs an app's command. The id prefix and the action are two separate
/// guards, and each one must refuse on its own, so a copy with a user's id is never editable either.
@Suite("App command buttons are not editable")
struct ButtonEditabilityAppCommandTests {
    private static let action = BarAction.appCommand(button: "app.herdr.split-right")

    /// Input: an app command button with a user id ("button-split") and one with the preset's own id
    /// ("app.herdr.split-right"). Expected: neither is editable. Why: a user's copy of the command must refuse on its
    /// action alone, and the preset's copy refuses on its id as well.
    @Test("an app command button is not editable, whether its id is a user id or a preset id")
    func appCommandIsNeverEditable() {
        let userCopy = BarItem(id: "button-split", kind: .button(Self.action), title: "Split")
        let presetCopy = BarItem(
            id: "app.herdr.split-right", kind: .button(Self.action), title: "Split Right")
        #expect(!ButtonEditability.isEditable(userCopy))
        #expect(!ButtonEditability.isEditable(presetCopy))
    }

    /// Input: the same user copy of an app command button. Expected: the builder has no draft to edit it with, so
    /// `ButtonDraft(editing:)` gives nil. Why: a draft that opened on a command would let the builder save over it.
    @Test("the builder opens no draft for an app command button")
    func builderOpensNoDraftForIt() {
        let userCopy = BarItem(id: "button-split", kind: .button(Self.action), title: "Split")
        #expect(ButtonDraft(editing: userCopy) == nil)
    }
}
