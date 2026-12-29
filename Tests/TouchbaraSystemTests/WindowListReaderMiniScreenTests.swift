import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Window list reader for the mini screen")
struct WindowListReaderMiniScreenTests {
    /// Bounds as the window server writes them: a dictionary with X, Y, Width and Height.
    static var fullBounds: [String: Any] { ["X": 0, "Y": 0, "Width": 1728, "Height": 1117] }

    /// A window-list entry with the keys the mini screen read uses. Pass nil to leave a key out.
    static func entry(
        number: Int? = 9001, bounds: [String: Any]? = fullBounds, alpha: Double? = 1, sharing: Int? = 1
    ) -> [String: Any] {
        var entry: [String: Any] = [kCGWindowOwnerPID as String: 4242, kCGWindowLayer as String: 0]
        if let number { entry[kCGWindowNumber as String] = number }
        if let bounds { entry[kCGWindowBounds as String] = bounds }
        if let alpha { entry[kCGWindowAlpha as String] = alpha }
        if let sharing { entry[kCGWindowSharingState as String] = sharing }
        return entry
    }

    @Test("a window keeps its number, its alpha and its sharing state, with its owner and bounds")
    func keepsOpacityAndSharing() {
        // Input: one entry for window 9001 of process 4242 with alpha 0.5 and sharing state 2. Expected: one
        // read with the same number, owner and bounds, the alpha 0.5 and the sharing state 2.
        let reads = WindowListReader.reads(from: [Self.entry(alpha: 0.5, sharing: 2)])
        #expect(reads.count == 1)
        #expect(reads.first?.window.windowNumber == 9001)
        #expect(reads.first?.window.ownerPID == 4242)
        #expect(reads.first?.window.bounds == CGRect(x: 0, y: 0, width: 1728, height: 1117))
        #expect(reads.first?.alpha == 0.5)
        #expect(reads.first?.sharingState == 2)
    }

    @Test("an absent alpha or sharing state reads as nil, and the window is still kept")
    func absentValuesReadAsNil() {
        // Input: one entry with neither an alpha nor a sharing state. Expected: one read with both values nil, as
        // the covering rule then treats the window as opaque.
        let reads = WindowListReader.reads(from: [Self.entry(alpha: nil, sharing: nil)])
        #expect(reads.count == 1)
        #expect(reads.first?.alpha == nil)
        #expect(reads.first?.sharingState == nil)
    }

    @Test("a fully transparent window is dropped, as the bar's own window list reader drops it")
    func transparentWindowIsDropped() {
        // Input: one entry with alpha 0. Expected: no read, since a window that is fully transparent hides nothing.
        #expect(WindowListReader.reads(from: [Self.entry(alpha: 0)]).isEmpty)
    }

    @Test("an entry without bounds is dropped, since its place on the screen is unknown")
    func entryWithoutBoundsIsDropped() {
        // Input: one entry with no bounds. Expected: no read.
        #expect(WindowListReader.reads(from: [Self.entry(bounds: nil)]).isEmpty)
    }

    @Test("a window with no number is kept with a nil number, so the covering rule can treat it as unknown")
    func entryWithoutNumberIsKept() {
        // Input: one entry with no window number. Expected: one read whose window has no number.
        let reads = WindowListReader.reads(from: [Self.entry(number: nil)])
        #expect(reads.count == 1)
        #expect(reads.first?.window.windowNumber == nil)
    }
}
