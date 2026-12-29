import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The covering rule on a window list of 28 windows, recorded from a real screen. The owners and the window
/// numbers are aliased, and no window name is kept. Each row is the window server's layer and bounds as
/// recorded; the alpha is not in the recording, so each test gives the overlays its alpha.
@Suite("Mini screen covering on a recorded window list")
struct MiniScreenRecordedDumpTests {
    /// One recorded window: its layer, its owner alias and its bounds in top-left global points.
    struct RecordedWindow {
        let layer: Int
        let owner: Int
        let bounds: CGRect
    }

    /// The built-in display, which the full-display windows cover.
    static let fullDisplay = CGRect(x: 0, y: 0, width: 1736, height: 1133)

    /// The overlay on layer 2001, far larger than the display.
    static let oversizedOverlay = CGRect(x: -15000, y: -15000, width: 30000, height: 30000)

    /// The recorded windows, front to back.
    static let rows: [RecordedWindow] = [
        RecordedWindow(layer: 26, owner: 2001, bounds: fullDisplay),
        RecordedWindow(layer: 2_147_483_646, owner: 2002, bounds: fullDisplay),
        RecordedWindow(layer: 2004, owner: 2003, bounds: fullDisplay),
        RecordedWindow(layer: 2001, owner: 2003, bounds: oversizedOverlay),
        RecordedWindow(layer: 25, owner: 2001, bounds: CGRect(x: 0, y: 0, width: 1736, height: 45)),
        RecordedWindow(layer: 19, owner: 2099, bounds: CGRect(x: 0, y: 1073, width: 1736, height: 60)),
        RecordedWindow(layer: 0, owner: 2004, bounds: CGRect(x: 298, y: 61, width: 1390, height: 924)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: -7, y: 302, width: 66, height: 82)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: 16, y: 215, width: 129, height: 153)),
        RecordedWindow(layer: 0, owner: 2006, bounds: CGRect(x: 16, y: 215, width: 129, height: 153)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: -7, y: 482, width: 66, height: 82)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: 31, y: 376, width: 160, height: 155)),
        RecordedWindow(layer: 0, owner: 2007, bounds: CGRect(x: 31, y: 376, width: 160, height: 155)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: 16, y: 389, width: 132, height: 130)),
        RecordedWindow(layer: 0, owner: 2007, bounds: CGRect(x: 16, y: 389, width: 132, height: 130)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: -7, y: 662, width: 66, height: 82)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: 16, y: 556, width: 160, height: 150)),
        RecordedWindow(layer: 0, owner: 2008, bounds: CGRect(x: 16, y: 556, width: 160, height: 150)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: -7, y: 788, width: 66, height: 82)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: 47, y: 716, width: 148, height: 116)),
        RecordedWindow(layer: 0, owner: 2009, bounds: CGRect(x: 47, y: 716, width: 148, height: 116)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: 31, y: 716, width: 150, height: 116)),
        RecordedWindow(layer: 0, owner: 2009, bounds: CGRect(x: 31, y: 716, width: 150, height: 116)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: 15, y: 716, width: 152, height: 116)),
        RecordedWindow(layer: 0, owner: 2009, bounds: CGRect(x: 15, y: 716, width: 152, height: 116)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: -7, y: 914, width: 66, height: 82)),
        RecordedWindow(layer: 0, owner: 2005, bounds: CGRect(x: 16, y: 840, width: 95, height: 118)),
        RecordedWindow(layer: 0, owner: 2010, bounds: CGRect(x: 16, y: 840, width: 95, height: 118))
    ]

    /// The four full-display overlays at the top of the list, above every app window: rows 0 to 3.
    static let overlayRows = 0..<4

    /// The app window the swipes aim at: row 6, which the list holds with its number aliased to 1006.
    static let target = MiniScreenTarget(windowNumber: 1006, ownerPID: 2004)

    /// A spot inside the target window, which none of the bar or the menu strip holds.
    static let spotOnTarget = CGPoint(x: 700, y: 500)

    /// A spot inside the bar's row, which row 5 holds.
    static let spotUnderBar = CGPoint(x: 800, y: 1100)

    /// One window-list entry for row `index`, with its number aliased to 1000 plus the index, and the given alpha.
    static func entry(_ index: Int, alpha: Double?) -> [String: Any] {
        let row = rows[index]
        let bounds: [String: Any] = [
            "X": Int(row.bounds.minX), "Y": Int(row.bounds.minY),
            "Width": Int(row.bounds.width), "Height": Int(row.bounds.height)
        ]
        var entry: [String: Any] = [
            kCGWindowOwnerPID as String: row.owner,
            kCGWindowLayer as String: row.layer,
            kCGWindowNumber as String: 1000 + index,
            kCGWindowBounds as String: bounds,
            kCGWindowSharingState as String: 1
        ]
        if let alpha {
            entry[kCGWindowAlpha as String] = alpha
        }
        return entry
    }

    /// The surface the controller would build from one read of the recorded list, with the built-in display frame.
    /// The overlays are at `overlayAlpha` and every other window at alpha 1. The read goes through the reader's own
    /// parsing, as the app's read does.
    static func surface(overlayAlpha: Double) -> MiniScreenSurface {
        let entries = rows.indices.map { index in
            entry(index, alpha: overlayRows.contains(index) ? overlayAlpha : 1.0)
        }
        let reads = WindowListReader.reads(from: entries)
        return MiniScreenSurface.make(
            outlines: [], reads: reads, clickThroughNumbers: [], displayFrames: [Self.fullDisplay])
    }

    @Test(
        "a spot in an app window that nothing above covers reads not covered, when the overlays are transparent"
    )
    func spotOnUncoveredAppWindowReadsNotCovered() {
        // Input: the recorded list with the four full-display overlays at alpha 0, so the reader drops them, and a spot
        // inside the target app window (row 6). Expected: the spot reads not covered, since no window above the target
        // holds it. The alpha of the overlays is not in the recording, so this is the case the live read must confirm.
        let surface = Self.surface(overlayAlpha: 0)
        #expect(surface.isCovered(Self.spotOnTarget, above: Self.target) == false)
    }

    @Test("a spot under the bar reads covered, whether or not the overlays are transparent")
    func spotUnderBarReadsCovered() {
        // Input: the same spot under the bar's row (row 5), with the overlays at alpha 0 and then at alpha 1. Expected:
        // covered both times, since the bar window lies above the target and holds the spot.
        #expect(Self.surface(overlayAlpha: 0).isCovered(Self.spotUnderBar, above: Self.target) == true)
        #expect(Self.surface(overlayAlpha: 1).isCovered(Self.spotUnderBar, above: Self.target) == true)
    }

    @Test(
        "if the overlays read opaque, a spot in an app window reads not covered, since they hold the display above the menu bar"
    )
    func opaqueOverlaysDoNotCoverTheSpot() {
        // Input: the same spot inside the target app window, with the four full-display overlays at alpha 1 (the
        // live dump read them as opaque) and the built-in display frame that the controller passes. Expected:
        // not covered, since the overlays sit above the menu bar (layer 25) and hold the whole display. A
        // full-display overlay above the menu bar does not cover.
        let surface = Self.surface(overlayAlpha: 1)
        #expect(surface.isCovered(Self.spotOnTarget, above: Self.target) == false)
    }
}
