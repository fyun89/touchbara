import Testing

@testable import TouchbaraCore

@Suite("Full screen decision: the geometry, menu bar and Accessibility signals")
struct FullScreenDecisionTests {
    /// Runs the decision with its four inputs: the geometry verdict, the menu bar window verdict, the AXFullScreen flag
    /// (nil when it cannot be read), and whether Accessibility is granted.
    static func covered(geometry: Bool, menuBar: Bool, flag: Bool?, granted: Bool) -> Bool {
        FullScreenDecision.isCovered(
            geometryCovers: geometry, belowMenuBarCovers: menuBar, axFullScreen: flag,
            accessibilityGranted: granted)
    }

    @Test("a window that covers the display hides the bar even when the flag cannot be read")
    func geometryAloneCovers() {
        // Input: geometry true, menu bar false, flag nil, Accessibility granted. Expected: true, as before the flag.
        #expect(FullScreenDecisionTests.covered(geometry: true, menuBar: false, flag: nil, granted: true))
    }

    @Test("a false flag does not cancel a geometry verdict, because either signal is enough")
    func falseFlagDoesNotCancelGeometry() {
        // Input: geometry true, menu bar false, flag false, Accessibility granted. Expected: true.
        #expect(FullScreenDecisionTests.covered(geometry: true, menuBar: false, flag: false, granted: true))
    }

    @Test("the flag alone hides the bar when the geometry misses, as for a browser in true full screen")
    func flagAloneCovers() {
        // Input: geometry false (the browser window starts 45 points down), menu bar false, flag true, Accessibility
        // granted. Expected: true. This is the case the flag exists for.
        #expect(FullScreenDecisionTests.covered(geometry: false, menuBar: false, flag: true, granted: true))
    }

    @Test("the menu bar window signal alone hides the bar with Accessibility granted, even with no flag")
    func menuBarSignalAloneCovers() {
        // Input: geometry false, menu bar true (the MenuBarAgent window is on screen and the browser fits it), flag nil,
        // Accessibility granted. Expected: true, so the bar hides for a browser in true full screen whose flag is unread.
        #expect(FullScreenDecisionTests.covered(geometry: false, menuBar: true, flag: nil, granted: true))
    }

    @Test("the menu bar window signal and a false flag together still hide the bar, since either is enough")
    func menuBarSignalAndFalseFlagCover() {
        // Input: geometry false, menu bar true, flag false, Accessibility granted. Expected: true.
        #expect(FullScreenDecisionTests.covered(geometry: false, menuBar: true, flag: false, granted: true))
    }

    @Test("a zoomed browser keeps the bar: no signal says full screen")
    func zoomedBrowserKeepsTheBar() {
        // Input: geometry false (the zoomed window starts 45 points down), menu bar false (no layer 25 window), flag
        // false, Accessibility granted. Expected: false, so the bar stays.
        #expect(!FullScreenDecisionTests.covered(geometry: false, menuBar: false, flag: false, granted: true))
    }

    @Test("an unreadable flag adds nothing, so the answer is the other signals")
    func unreadableFlagAddsNothing() {
        // Input: geometry false, menu bar false, flag nil (no focused window, or the value cannot be read), Accessibility
        // granted. Expected: false.
        #expect(!FullScreenDecisionTests.covered(geometry: false, menuBar: false, flag: nil, granted: true))
    }

    @Test("without the Accessibility grant the flag is ignored, so a true flag does not hide the bar")
    func flagIgnoredWithoutGrant() {
        // Input: geometry false, menu bar false, flag true, Accessibility not granted. Expected: false, as before.
        #expect(!FullScreenDecisionTests.covered(geometry: false, menuBar: false, flag: true, granted: false))
    }

    @Test("the menu bar window signal counts without the grant, since it reads no Accessibility")
    func menuBarSignalCountsWithoutGrant() {
        // Input: geometry false, menu bar true, flag nil, Accessibility not granted. Expected: true. Only the AXFullScreen
        // flag needs the grant.
        #expect(FullScreenDecisionTests.covered(geometry: false, menuBar: true, flag: nil, granted: false))
    }

    @Test("without the Accessibility grant the geometry verdict still hides the bar")
    func geometryStillCoversWithoutGrant() {
        // Input: geometry true, menu bar false, flag nil, Accessibility not granted. Expected: true, exactly as before.
        #expect(FullScreenDecisionTests.covered(geometry: true, menuBar: false, flag: nil, granted: false))
    }

    @Test("without the grant and without a geometry verdict nothing hides the bar")
    func nothingCoversWithoutGrant() {
        // Input: geometry false, menu bar false, flag nil, Accessibility not granted. Expected: false.
        #expect(!FullScreenDecisionTests.covered(geometry: false, menuBar: false, flag: nil, granted: false))
    }
}
