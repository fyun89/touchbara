import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen scene")
struct MiniScreenSceneTests {
    /// The built-in display: 1736 by 1133 points, from the origin.
    static let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)

    /// The bar's row: 40 points high, its top edge at y 1093.
    static let bar = MiniScreenBar(display: display, row: CGRect(x: 0, y: 1093, width: 1736, height: 40))

    /// The gap between the panel and the bar, in points.
    static let gap: CGFloat = 6

    /// The shown panel on the right for a 260 point map: 284 points wide (24 for the strip and 260 for the
    /// map), 170 points high (260 by 1133 over 1736, rounded), and its bottom six points above the bar.
    static let shownRight = CGRect(x: 1452, y: 917, width: 284, height: 170)

    /// The scene for the given settings, on `bar` unless a test passes another bar.
    static func make(
        side: MiniScreenSide = .right, isEnabled: Bool = true, isShown: Bool = true, width: CGFloat = 260,
        bar: MiniScreenBar? = bar
    ) -> MiniScreenScene {
        MiniScreenScene.make(
            preferences: MiniScreenPreferences(
                isEnabled: isEnabled, side: side, width: width, isShown: isShown),
            bar: bar, gap: gap)
    }

    @Test("a shown panel on a visible bar is shown at the right edge, above the bar, on the map's projection")
    func shownPanelOnRight() {
        // Input: enabled, shown, right side, a 260 point map, the built-in display with the bar row at y 1093.
        // Expected: the panel visibility, the panel frame flush with the right edge and six points above the
        // bar, no notch, and a projection of the 260 point map on the display.
        let scene = Self.make()
        #expect(scene.visibility == .panel)
        #expect(scene.panelFrame == Self.shownRight)
        #expect(scene.notchFrames == nil)
        #expect(scene.projection?.mapWidth == 260)
        #expect(scene.projection?.display == Self.display)
    }

    @Test("a hidden panel leaves the notch at the edge and parks the panel off the screen")
    func hiddenPanelShowsNotch() {
        // Input: enabled, not shown, right side. Expected: the notch visibility, the notch frames the layout
        // gives for the bar, and the panel parked with its left edge on the display's right edge, so none of
        // it is on screen.
        let scene = Self.make(isShown: false)
        #expect(scene.visibility == .notch)
        #expect(
            scene.notchFrames
                == MiniScreenLayout.notch(
                    side: .right, display: Self.display, barRow: Self.bar.row, gap: Self.gap))
        #expect(scene.panelFrame == CGRect(x: 1736, y: 917, width: 284, height: 170))
    }

    @Test("the left side puts the shown panel at the left edge and parks the hidden panel off it")
    func leftSide() {
        // Input: enabled, left side, shown, then hidden. Expected: the shown panel starts at x 0, and the
        // hidden panel ends at x 0, so it is entirely off the left edge.
        let shown = Self.make(side: .left, isShown: true)
        #expect(shown.side == .left)
        #expect(shown.panelFrame == CGRect(x: 0, y: 917, width: 284, height: 170))
        let hidden = Self.make(side: .left, isShown: false)
        #expect(hidden.visibility == .notch)
        #expect(hidden.panelFrame?.maxX == 0)
    }

    @Test("a mini screen that is off shows nothing and has no notch, though its panel stays parked")
    func offShowsNothing() {
        // Input: disabled and shown, on a visible bar. Expected: the nothing visibility, no notch, and a
        // parked panel still with a projection, so the touch adapter has a map to answer to.
        let scene = Self.make(isEnabled: false, isShown: true)
        #expect(scene.visibility == .nothing)
        #expect(scene.notchFrames == nil)
        #expect(scene.panelFrame?.minX == 1736)
        #expect(scene.projection != nil)
    }

    @Test("a bar that is hidden, or missing, shows nothing and has no panel frame and no projection")
    func hiddenBarShowsNothing() {
        // Input: no bar at all, as with full screen, a closed lid or a mirrored display. Expected: the
        // nothing visibility, and no frames and no projection, so nothing is drawn or touched.
        let scene = Self.make(bar: nil)
        #expect(scene.visibility == .nothing)
        #expect(scene.panelFrame == nil)
        #expect(scene.notchFrames == nil)
        #expect(scene.projection == nil)
    }

    @Test("a width past either limit is cut to the limit: the minimum, and half the display")
    func widthIsClamped() {
        // Input: a width of 2000 on a 1736 point display, then a width of 50. Expected: the map is 868
        // points wide (half the display), and then 100 points wide (the minimum).
        #expect(Self.make(width: 2000).projection?.mapWidth == 868)
        #expect(Self.make(width: 50).projection?.mapWidth == 100)
    }

    @Test("a display with no width has no projection, so the scene shows nothing")
    func zeroWidthDisplayShowsNothing() {
        // Input: a bar on a display that is 0 points wide. Expected: the nothing visibility and no
        // projection or panel frame, so no division by the display width happens.
        let flat = MiniScreenBar(
            display: CGRect(x: 0, y: 0, width: 0, height: 1133),
            row: CGRect(x: 0, y: 1093, width: 0, height: 40))
        let scene = Self.make(bar: flat)
        #expect(scene.visibility == .nothing)
        #expect(scene.projection == nil)
        #expect(scene.panelFrame == nil)
    }
}
