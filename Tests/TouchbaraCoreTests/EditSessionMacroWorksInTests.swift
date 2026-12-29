import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// A macro button the builder adds or changes keeps its Works in list. The list is part of the button's definition,
/// so an add or a change that dropped it would widen the button to every app.
@Suite("Macro buttons keep their Works in list in the edit session")
struct EditSessionMacroWorksInTests {
    private static let terminal = "com.apple.Terminal"
    private static let vscode = "com.microsoft.VSCode"
    private static let measure = ButtonWidth(titleWidth: { CGFloat($0.count) * 7 }, iconWidth: 18, gap: 4)

    /// Input: a Type Text button "Approve" that works in Terminal, added with no selected row on a 1200 point bar.
    /// Expected: the add is shown under its id, and the button in the session still works in Terminal. Why: a builder
    /// add keeps the list the draft made, so the button does not widen to every app.
    @Test("an added Type Text button keeps its Works in list")
    func addKeepsTheTypedList() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let item = BarItem(
            id: "approve", kind: .button(.typeText("Approve")), title: "Approve", worksIn: [Self.terminal])
        let outcome = session.addButton(item, after: nil, width: Self.measure)
        #expect(outcome == .shown(id: "approve"))
        let added = try #require(session.items.first { $0.id == "approve" })
        #expect(added.worksIn == [Self.terminal])
    }

    /// Input: a Run Steps button with one wait step that works in VS Code, added with no selected row. Expected: the
    /// add is shown, and the button in the session still works in VS Code. Why: the list of a Run Steps button is kept
    /// on add in the same way as the list of a Type Text button.
    @Test("an added Run Steps button keeps its Works in list")
    func addKeepsTheStepsList() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let item = BarItem(
            id: "run", kind: .button(.steps([.wait(milliseconds: 300)])), title: "Run", worksIn: [Self.vscode]
        )
        let outcome = session.addButton(item, after: nil, width: Self.measure)
        #expect(outcome == .shown(id: "run"))
        let added = try #require(session.items.first { $0.id == "run" })
        #expect(added.worksIn == [Self.vscode])
    }

    /// Input: a Type Text button "Approve" that works in Terminal, on the function-key group and on the media-keys
    /// group, replaced by the same button that works in VS Code. Expected: the change is applied, and both copies work
    /// in VS Code only. Why: a change reaches every copy of the button, and each copy takes the list the builder saved.
    @Test("a changed Type Text button takes the new Works in list in every copy")
    func replaceTakesTheNewList() throws {
        let copy = BarItem(
            id: "approve", kind: .button(.typeText("Approve")), title: "Approve", worksIn: [Self.terminal])
        let config = EditFixtures.config(functionKeys: [copy], controls: [copy])
        var session = try EditFixtures.session(config, width: 1200)
        let changed = BarItem(
            id: "approve", kind: .button(.typeText("Approve")), title: "Approve", worksIn: [Self.vscode])
        let outcome = session.replaceButton("approve", with: changed, width: Self.measure)
        #expect(outcome == .applied)
        let keys = try #require(session.resultingConfig.items(for: PrebuiltGroups.functionKeys.id))
        let media = try #require(session.resultingConfig.items(for: PrebuiltGroups.mediaKeys.id))
        #expect(keys.first?.worksIn == [Self.vscode])
        #expect(media.first?.worksIn == [Self.vscode])
    }
}
