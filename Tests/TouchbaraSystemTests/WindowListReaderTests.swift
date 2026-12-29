import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Window list reader")
struct WindowListReaderTests {
    /// Bounds as the window server writes them: a dictionary with X, Y, Width and Height.
    static var fullBounds: [String: Any] { ["X": 0, "Y": 0, "Width": 1728, "Height": 1117] }

    /// A window-list entry with the keys the reader uses. Pass nil to leave a key out. Alpha 1 is fully opaque.
    static func entry(
        pid: Int? = 4242, layer: Int? = 0, bounds: [String: Any]? = fullBounds, alpha: Double? = 1
    ) -> [String: Any] {
        var entry: [String: Any] = [:]
        if let pid { entry[kCGWindowOwnerPID as String] = pid }
        if let layer { entry[kCGWindowLayer as String] = layer }
        if let bounds { entry[kCGWindowBounds as String] = bounds }
        if let alpha { entry[kCGWindowAlpha as String] = alpha }
        return entry
    }

    @Test("an entry with an owner, a layer and bounds becomes a window with those three values")
    func readsOwnerLayerAndBounds() {
        // Input: one entry with owner 4242, layer 0 and the full display bounds. Expected: one window with owner 4242,
        // layer 0 and a frame of 1728 by 1117 at the origin.
        let windows = WindowListReader.windows(from: [WindowListReaderTests.entry()])
        let expected = OnScreenWindow(
            ownerPID: 4242, layer: 0, bounds: CGRect(x: 0, y: 0, width: 1728, height: 1117))
        #expect(windows == [expected])
    }

    @Test("an entry without bounds, an owner or a layer is skipped")
    func incompleteEntriesAreSkipped() {
        // Input: three entries, each missing one of the three values. Expected: none of them becomes a window.
        let entries = [
            WindowListReaderTests.entry(bounds: nil),
            WindowListReaderTests.entry(pid: nil),
            WindowListReaderTests.entry(layer: nil)
        ]
        #expect(WindowListReader.windows(from: entries).isEmpty)
    }

    @Test("an owner too large to be a process id is skipped")
    func ownerOutOfRangeIsSkipped() {
        // Input: one entry whose owner is one above the largest 32 bit number. Expected: no window, because it
        // cannot be a process id.
        let entries = [WindowListReaderTests.entry(pid: Int(Int32.max) + 1)]
        #expect(WindowListReader.windows(from: entries).isEmpty)
    }

    @Test("the readable entries are kept when others in the same list are skipped")
    func readableEntriesSurvive() {
        // Input: an entry without an owner, then a complete entry. Expected: one window, the complete one.
        let entries = [WindowListReaderTests.entry(pid: nil), WindowListReaderTests.entry(pid: 7)]
        let windows = WindowListReader.windows(from: entries)
        #expect(windows.map(\.ownerPID) == [7])
    }

    @Test("an empty list gives no windows")
    func emptyListGivesNoWindows() {
        // Input: no entries. Expected: no windows.
        #expect(WindowListReader.windows(from: []).isEmpty)
    }

    @Test("a window with alpha 0 is fully transparent and is skipped")
    func transparentWindowIsSkipped() {
        // Input: one complete entry with alpha 0. Expected: no window, because nothing is drawn.
        #expect(WindowListReader.windows(from: [WindowListReaderTests.entry(alpha: 0)]).isEmpty)
    }

    @Test("a window with no alpha value counts as visible and is kept")
    func windowWithoutAlphaIsKept() {
        // Input: one complete entry without an alpha value. Expected: one window, owned by process 4242.
        let windows = WindowListReader.windows(from: [WindowListReaderTests.entry(alpha: nil)])
        #expect(windows.map(\.ownerPID) == [4242])
    }

    @Test("the window number is read when the entry has one")
    func readsWindowNumberWhenPresent() {
        // Input: one complete entry that also carries window number 9001. Expected: one window whose window number is
        // 9001, the number the window server gives that window, which the mini screen uses to raise it.
        var entry = WindowListReaderTests.entry()
        entry[kCGWindowNumber as String] = 9001
        let windows = WindowListReader.windows(from: [entry])
        #expect(windows.map(\.windowNumber) == [9001])
    }

    @Test("the window number is nil when the entry has none")
    func windowNumberIsNilWhenAbsent() {
        // Input: one complete entry without a window number. Expected: one window with no window number, so the
        // mini screen has only the window's frame to match it by.
        let windows = WindowListReader.windows(from: [WindowListReaderTests.entry()])
        #expect(windows.map(\.windowNumber) == [nil])
    }
}
