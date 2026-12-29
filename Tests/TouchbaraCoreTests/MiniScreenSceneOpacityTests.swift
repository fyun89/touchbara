import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The two opacities a scene carries: the alpha of the map ground and the alpha of the fill of each window outline.
/// The scene takes them from the preferences, in every case, so the view has one place to read them from whether it
/// draws the shown panel, the parked notch, or nothing at all.
@Suite("Mini screen scene opacity")
struct MiniScreenSceneOpacityTests {
    /// The place the scenes are built for, copied from the scene tests so this file reads on its own.
    private enum Place {
        /// The built-in display: 1736 by 1133 points, from the origin.
        static let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)
        /// The bar over its bottom: its row is 40 points high, with its top edge at y 1093.
        static let bar = MiniScreenBar(
            display: Place.display, row: CGRect(x: 0, y: 1093, width: 1736, height: 40))
        /// The gap between the panel and the bar, in points.
        static let gap: CGFloat = 6
    }

    /// The scene `preferences` asks for on `Place.bar`, unless a test asks for another bar.
    private static func make(
        _ preferences: MiniScreenPreferences, bar: MiniScreenBar? = Place.bar
    ) -> MiniScreenScene {
        MiniScreenScene.make(preferences: preferences, bar: bar, gap: Place.gap)
    }

    @Test("a scene for the default preferences carries 0.85 for the map and full opacity for the window fill")
    func defaultPreferencesCarryTheOpacityDefaults() {
        // Input: the preferences made with no arguments, on a visible bar. Expected: a panel scene with the map
        // opacity 0.85 and the window opacity 1. Why: those are the values the panel is drawn with today, so the
        // view finds the look it has now in the scene instead of hard-coding it.
        let scene = Self.make(MiniScreenPreferences())
        #expect(scene.visibility == .panel)
        #expect(scene.mapOpacity == 0.85)
        #expect(scene.windowOpacity == 1)
    }

    @Test("a scene for a shown panel carries the two opacities of its preferences")
    func shownPanelCarriesTheOpacities() {
        // Input: the map opacity 0.5 and the window opacity 0.7, with the panel shown on a visible bar. Expected:
        // the panel visibility and both opacities as stored. Why: the sliders apply live, so the scene the view
        // presents must carry the value the user just set.
        let scene = Self.make(MiniScreenPreferences(mapOpacity: 0.5, windowOpacity: 0.7))
        #expect(scene.visibility == .panel)
        #expect(scene.mapOpacity == 0.5)
        #expect(scene.windowOpacity == 0.7)
    }

    @Test("the notch scene of a hidden panel carries the two opacities too")
    func notchSceneCarriesTheOpacities() {
        // Input: the same two opacities with the panel hidden. Expected: the notch visibility and both opacities,
        // so a view that builds the hidden panel from the scene still holds the values the settings give.
        let scene = Self.make(MiniScreenPreferences(isShown: false, mapOpacity: 0.5, windowOpacity: 0.7))
        #expect(scene.visibility == .notch)
        #expect(scene.mapOpacity == 0.5)
        #expect(scene.windowOpacity == 0.7)
    }

    @Test("the scene that shows nothing, with no bar, still carries the two opacities")
    func sceneWithNoBarCarriesTheOpacities() {
        // Input: the same two opacities and no bar at all, as with full screen or a closed lid. Expected: the
        // nothing visibility, no panel frame, and both opacities, so nothing about the settings is lost when the
        // bar comes back.
        let scene = Self.make(MiniScreenPreferences(mapOpacity: 0.5, windowOpacity: 0.7), bar: nil)
        #expect(scene.visibility == .nothing)
        #expect(scene.panelFrame == nil)
        #expect(scene.mapOpacity == 0.5)
        #expect(scene.windowOpacity == 0.7)
    }

    @Test("the scene of a mini screen that is off carries the two opacities")
    func offSceneCarriesTheOpacities() {
        // Input: the same two opacities with the mini screen turned off, on a visible bar. Expected: the nothing
        // visibility and both opacities, because the scene is built from the preferences whatever is visible.
        let scene = Self.make(MiniScreenPreferences(isEnabled: false, mapOpacity: 0.5, windowOpacity: 0.7))
        #expect(scene.visibility == .nothing)
        #expect(scene.mapOpacity == 0.5)
        #expect(scene.windowOpacity == 0.7)
    }

    @Test("two scenes that differ only in an opacity are not equal")
    func scenesThatDifferOnlyInOpacityAreNotEqual() {
        // Input: two scenes on the same bar with the same settings, except one window opacity: 0.7 and 0.75.
        // Expected: the scenes unequal, with the very same panel frame, because equality of a scene must feel the
        // opacity a view draws and must not report a change the user cannot see.
        let shown = Self.make(MiniScreenPreferences(mapOpacity: 0.5, windowOpacity: 0.7))
        let other = Self.make(MiniScreenPreferences(mapOpacity: 0.5, windowOpacity: 0.75))
        #expect(shown.panelFrame == other.panelFrame)
        #expect(shown.mapOpacity == other.mapOpacity)
        #expect(shown != other)
    }
}
