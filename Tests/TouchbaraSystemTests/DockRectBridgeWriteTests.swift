import CoreGraphics
import Testing

@testable import TouchbaraSystem

@Suite("Dock rect writes")
struct DockRectBridgeWriteTests {
    /// The rect the Dock reports while it is auto-hidden on the bug screen: no height, on the bottom edge.
    static let autohiddenRect = CGRect(x: 417, y: 1133, width: 902, height: 0)

    @Test("a rect with no height but a width is written, because the auto-hidden Dock reports one")
    func zeroHeightWithWidthIsWritten() {
        // Input: the auto-hidden Dock's own rect, zero height and a width of 902. Expected: written. Restoring it on
        // quit needs this write; refusing it left the Dock with the bar's strip.
        #expect(DockRectBridge.canWrite(DockRectBridgeWriteTests.autohiddenRect))
    }

    @Test("a rect with a height and a width is written")
    func positiveRectIsWritten() {
        // Input: the full-width strip for a 40 point bar at the bottom edge. Expected: written.
        #expect(DockRectBridge.canWrite(CGRect(x: 0, y: 1093, width: 1736, height: 40)))
    }

    @Test("a rect with no width is refused, whatever its height")
    func zeroWidthIsRefused() {
        // Input: zero width with a height of 40, and zero width with no height. Expected: both refused.
        #expect(!DockRectBridge.canWrite(CGRect(x: 0, y: 1093, width: 0, height: 40)))
        #expect(!DockRectBridge.canWrite(CGRect(x: 0, y: 1133, width: 0, height: 0)))
    }
}
