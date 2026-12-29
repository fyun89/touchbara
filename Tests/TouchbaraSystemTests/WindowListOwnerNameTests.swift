import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Window list reader: the owner name")
struct WindowListOwnerNameTests {
    /// A window-list entry for the menu bar's window: owner process 809, layer 25, the top 45 points, alpha 1. The owner
    /// name is added only when one is given. No window title is ever part of an entry the reader uses.
    static func entry(ownerName: String?) -> [String: Any] {
        var entry: [String: Any] = [
            kCGWindowOwnerPID as String: 809,
            kCGWindowLayer as String: 25,
            kCGWindowBounds as String: ["X": 0, "Y": 0, "Width": 1736, "Height": 45],
            kCGWindowAlpha as String: 1.0
        ]
        if let ownerName {
            entry[kCGWindowOwnerName as String] = ownerName
        }
        return entry
    }

    @Test("the owner name of a window is kept, so the menu bar window can be told apart")
    func ownerNameIsKept() {
        // Input: one entry owned by MenuBarAgent at layer 25. Expected: one window whose owner name is MenuBarAgent.
        let entries = [WindowListOwnerNameTests.entry(ownerName: "MenuBarAgent")]
        let windows = WindowListReader.windows(from: entries)
        #expect(windows.map(\.ownerName) == ["MenuBarAgent"])
    }

    @Test("a window without an owner name is still kept, with no name, so the geometry rules still see it")
    func missingOwnerNameKeepsTheWindow() {
        // Input: one complete entry with no owner name. Expected: one window, and its owner name is nil.
        let windows = WindowListReader.windows(from: [WindowListOwnerNameTests.entry(ownerName: nil)])
        #expect(windows.count == 1)
        #expect(windows.first?.ownerName == nil)
    }
}
