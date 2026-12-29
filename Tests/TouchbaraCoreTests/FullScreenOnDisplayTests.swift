import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Full screen rule: a window's frame on the main display")
struct FullScreenOnDisplayTests {
    /// The main display as measured: 1736 by 1133 points, with its top edge at 0.
    static let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)

    /// Whether `frame` lies on the main display, by the rule under test.
    static func onMain(_ frame: CGRect) -> Bool {
        FullScreenRule.frameIsOnDisplay(frame, display: FullScreenOnDisplayTests.display)
    }

    @Test("a frame equal to the main display is on the main display")
    func displayFrameIsOnMain() {
        // Input: a frame equal to the main display. Expected: true, so a full screen window there keeps its flag.
        #expect(FullScreenOnDisplayTests.onMain(FullScreenOnDisplayTests.display))
    }

    @Test("the measured browser frame, which starts 45 points down, is on the main display")
    func measuredBrowserFrameIsOnMain() {
        // Input: a frame at (0, 45) of 1736 by 1088, the browser in true full screen. Expected: true.
        #expect(FullScreenOnDisplayTests.onMain(CGRect(x: 0, y: 45, width: 1736, height: 1088)))
    }

    @Test("a full screen window on a display to the right of the main display is not on the main display")
    func windowOnDisplayToTheRightIsNotOnMain() {
        // Input: a 1920 by 1080 frame that starts at x 1736, the edge of the main display. Expected: false.
        #expect(!FullScreenOnDisplayTests.onMain(CGRect(x: 1736, y: 0, width: 1920, height: 1080)))
    }

    @Test("a full screen window on a display to the left, at negative x, is not on the main display")
    func windowOnDisplayToTheLeftIsNotOnMain() {
        // Input: a 1920 by 1080 frame that ends at x 0, the left edge of the main display. Expected: false.
        #expect(!FullScreenOnDisplayTests.onMain(CGRect(x: -1920, y: 0, width: 1920, height: 1080)))
    }

    @Test("a window on a display below the main display is not on the main display")
    func windowOnDisplayBelowIsNotOnMain() {
        // Input: a 1736 by 1000 frame that starts at y 1200, below the main display's bottom edge. Expected: false.
        #expect(!FullScreenOnDisplayTests.onMain(CGRect(x: 0, y: 1200, width: 1736, height: 1000)))
    }

    @Test("a frame that straddles the right edge counts by its centre")
    func straddlingFrameCountsByItsCentre() {
        // Input: a 600 point wide frame whose centre is 1500, inside the main display, and one whose centre is 1800,
        // past its right edge. Expected: true for the first, false for the second.
        #expect(FullScreenOnDisplayTests.onMain(CGRect(x: 1200, y: 0, width: 600, height: 1133)))
        #expect(!FullScreenOnDisplayTests.onMain(CGRect(x: 1500, y: 0, width: 600, height: 1133)))
    }
}
