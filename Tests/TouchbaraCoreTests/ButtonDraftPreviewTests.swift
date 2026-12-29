import Foundation
import Testing

@testable import TouchbaraCore

/// The bar item the sheet previews: the button as it would be made, even before its target is
/// complete, and the same item Add makes once Add is allowed. Pure, and never saved.
@Suite("Button draft preview")
struct ButtonDraftPreviewTests {
    private static let safari = URL(fileURLWithPath: "/Applications/Safari.app")

    /// Input: a Send Shortcut draft with the title "Deploy" typed and no shortcut recorded. Expected: the preview has
    /// that title and the kind's default symbol. Why: the preview follows every change, before Add is allowed.
    @Test("the preview shows the typed title and the default icon before the target is complete")
    func previewFollowsTheTypedTitle() {
        var draft = ButtonDraft(type: .sendShortcut)
        draft.setTitle("Deploy")
        let preview = draft.previewItem(id: "button-deploy")
        #expect(preview.title == "Deploy")
        #expect(preview.symbol == "command")
    }

    /// Input: a title with spaces around it. Expected: the preview title is trimmed, as the made button's title is.
    /// Why: the preview must show the text and the width the made button gets.
    @Test("the preview title is trimmed as the made button's is")
    func previewTitleIsTrimmed() {
        var draft = ButtonDraft(type: .sendShortcut)
        draft.setTitle("  Deploy  ")
        #expect(draft.previewItem(id: "button-deploy").title == "Deploy")
    }

    /// Input: Open App with Safari chosen, so Add is allowed. Expected: the preview equals the item Add makes under the
    /// same id. Why: the preview is the button Add makes, so the width it shows is the width the bar gives it.
    @Test("the preview equals the item Add makes once Add is allowed")
    func previewEqualsTheMadeItem() throws {
        var draft = ButtonDraft()
        draft.chooseApp(Self.safari)
        let made = try #require(draft.item(id: "button-safari"))
        #expect(draft.previewItem(id: "button-safari") == made)
    }

    /// Input: Open App with Safari chosen and the app icon as the icon. Expected: the preview has the app icon image
    /// and
    /// no symbol. Why: App Icon is drawn as an image, so the preview takes no symbol.
    @Test("an app icon preview has the app icon image and no symbol")
    func appIconPreviewHasNoSymbol() {
        var draft = ButtonDraft()
        draft.chooseApp(Self.safari)
        let preview = draft.previewItem(id: "button-safari")
        #expect(preview.symbol == nil)
        #expect(preview.image == .appIcon)
    }
}
