import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// A config file store that holds no file: every read answers nil, so a draft starts on the config its owner holds,
/// which is the defaults here. The tests write nothing through it.
private final class NoFileStore: ConfigFileAccess, @unchecked Sendable {
    func read(_ url: URL) throws -> Data? {
        nil
    }

    func write(_ data: Data, to url: URL) throws {}
}

/// The Functions tab's draft counts the pin button the bar draws, as Edit Bar does. So a Show that the bar would drop
/// once the pin takes its room is refused in the tab too, and the tab never allows what the bar cannot draw (review
/// F2 of the Functions lane and the pin lane's merge notes).
@Suite("The Functions tab draft counts the pin button")
struct FunctionsDraftPinWidthTests {
    /// The config file of these tests, a path that no test creates on disk.
    private static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")

    /// A draft over the store with no file, whose owner holds the defaults.
    private func makeDraft() -> FunctionsDraft {
        let owner = ConfigOwner(
            startup: ConfigStartup(config: .defaults, message: nil, note: nil, access: .open),
            configURL: Self.file, locate: { $0 }, access: NoFileStore())
        return FunctionsDraft(fileURL: Self.file, access: NoFileStore(), owner: owner)
    }

    /// Input: the defaults with no file, loaded on the function-key group in a 1034 point bar, with "f12" hidden. The
    /// tab then shows "f12" again at the end of the row. Expected: the Show is refused with the bar-full note, the row
    /// keeps its twelve buttons, and the draft is not changed. Arithmetic: each button takes 60 + 6 = 66 points and the
    /// switch takes 148, so the twelve buttons and the switch take 940. The room is 1034 - 28 = 1006, and the pin's
    /// 38 + 6 = 44 points leave 22 points, which a 66 point button does not fit. Without the pin, 66 points would be
    /// free, which is exactly one button, so the Show would apply. Why: the draft counts the pin as the bar does.
    @Test("a Show the bar would drop once the pin is counted is refused with the bar-full note")
    func showRefusedWhenThePinTakesTheRoom() throws {
        let draft = makeDraft()
        #expect(draft.load(layer: PrebuiltGroups.functionKeys.id, barWidth: 1034))
        #expect(draft.hide("f12"))
        let index = try #require(draft.session?.inventory.firstIndex { $0.id == "f12" })
        #expect(draft.show(inventoryIndex: index, at: 12) == false)
        #expect(draft.message == EditRefusalNote.text(for: .barFull))
        #expect(draft.session?.items.count == 12)
    }
}
