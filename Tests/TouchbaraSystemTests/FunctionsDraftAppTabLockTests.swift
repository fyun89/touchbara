import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The Functions tab draft of a locked app tab: a button added to the tab is refused, the tab shows the lock
/// sentence, and the draft is left as it was.
@Suite("Functions tab draft: a button added to a locked app tab shows the lock sentence")
struct FunctionsDraftAppTabLockTests {
    // Input: the default config opened in the draft, with the draft's session replaced by Chrome's app tab over
    // sixteen plain groups, so that the copy is locked, and a builder button with a shortcut added to the copy.
    // Expected: the add is refused as appTabLocked, the tab's message is the lock sentence, and the session is
    // unchanged. Why: a locked tab takes no button, and the tab says why in the same words the edit refusal uses.
    @Test("a button added to a locked copy shows the lock sentence and changes nothing")
    func lockedAddShowsTheLockSentence() throws {
        let (_, draft) = try GroupFixture.opened()
        draft.session = try Self.lockedChromeTab()
        let before = draft.session
        var button = ButtonDraft(type: .sendShortcut)
        button.setShortcut(ButtonShortcut(keyCode: 40, modifiers: [.command]))
        button.setTitle("deploy")
        let outcome = draft.addButton(button, after: nil, width: PictureTabs.measure)
        #expect(outcome == ButtonAddOutcome.refused(.appTabLocked))
        #expect(draft.message == EditRefusalNote.text(for: .appTabLocked))
        #expect(draft.session == before)
    }

    /// Chrome's app tab over `GroupLimits.countRange.upperBound` empty groups, which is a full list, so the
    /// unchanged copy is locked.
    private static func lockedChromeTab() throws -> EditSession {
        var groups: [BarGroup] = []
        for number in 1...GroupLimits.countRange.upperBound {
            let id = try #require(GroupID("group-\(number)"))
            groups.append(BarGroup(id: id, name: "Group \(number)", items: []))
        }
        let config = ConfigDocument(barHeight: 40, groups: groups, unused: [])
        let chrome = try #require(AppPresets.preset(for: "com.google.Chrome"))
        return try #require(EditSession(config: config, appPreset: chrome, barWidth: 1200))
    }
}
