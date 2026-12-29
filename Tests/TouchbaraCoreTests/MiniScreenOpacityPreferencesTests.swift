import Testing

@testable import TouchbaraCore

/// The mini screen's two saved opacity settings: the map ground's opacity, which starts at today's 0.85, and the fill
/// of each window outline, which starts opaque. Each is a fraction between 0.3 and 1 on a five percent step, read
/// from a stored value or, when nothing is stored, from its default.
@Suite("Mini screen opacity preferences")
struct MiniScreenOpacityPreferencesTests {
    @Test("the two defaults are 0.85 for the map and full opacity for the window fill")
    func defaultsMatchTheLookToday() {
        // Input: the two defaults of the scale. Expected: 0.85 for the map and 1 for the window fill. Why: 0.85 is
        // the alpha the map ground has today and the window fill is opaque today, so a user who has never touched
        // the sliders sees the panel exactly as before.
        #expect(MiniScreenOpacity.defaultMap == 0.85)
        #expect(MiniScreenOpacity.defaultWindow == 1)
    }

    @Test("nothing stored gives each of the two opacities its default")
    func nothingStoredGivesTheDefaults() {
        // Input: no stored value for the map, and none for the window. Expected: 0.85 and 1. Why: a user who
        // updates the app has no saved opacity at all, so both settings start at the look the panel has today.
        #expect(MiniScreenOpacity.map(stored: nil) == 0.85)
        #expect(MiniScreenOpacity.window(stored: nil) == 1)
    }

    @Test("a stored map opacity on a step is kept, and one off it moves to the nearer step")
    func storedMapOpacityIsStepped() {
        // Input: the map opacity stored as 0.5, which is on a step, and as 0.83, which is not. Expected: 0.5 kept
        // as it is, and 0.83 read as 0.85. Why: a value on a step must come back unchanged, and a value off one
        // has no tick under it on the slider, so it is read as the nearest step.
        #expect(MiniScreenOpacity.map(stored: 0.5) == 0.5)
        #expect(MiniScreenOpacity.map(stored: 0.83) == 0.85)
    }

    @Test("a stored map opacity outside the range is held to the nearer end")
    func storedMapOpacityOutsideTheRangeIsClamped() {
        // Input: the map opacity stored as 0.1, below the range, and as 7, above it, as a hand-edited value can
        // hold. Expected: 0.3 and 1. Why: the panel draws the map at the stored fraction, so a fraction the scale
        // does not offer is clamped into the range instead of being drawn.
        #expect(MiniScreenOpacity.map(stored: 0.1) == 0.3)
        #expect(MiniScreenOpacity.map(stored: 7) == 1)
    }

    @Test("a stored map opacity that is not a number gives the map's default")
    func storedMapOpacityThatIsNotANumber() {
        // Input: NaN under the map key. Expected: 0.85, the default. Why: a broken reading has no place on the
        // map, and the map's own default stands in for it.
        #expect(MiniScreenOpacity.map(stored: Double.nan) == 0.85)
    }

    @Test("a stored window opacity is stepped, clamped, and read at the default when it is not a number")
    func storedWindowOpacityIsStepped() {
        // Input: the window opacity stored as 0.62, which is off a step, as -3, below the range, and as NaN.
        // Expected: 0.6, the nearest step; 0.3, the lower end; and 1, the window's default. Why: the window fill
        // reads the same fraction rule as the map, and each of the three keeps the panel drawable.
        #expect(MiniScreenOpacity.window(stored: 0.62) == 0.6)
        #expect(MiniScreenOpacity.window(stored: -3) == 0.3)
        #expect(MiniScreenOpacity.window(stored: Double.nan) == 1)
    }

    @Test("new preferences carry both opacity defaults")
    func newPreferencesCarryTheOpacityDefaults() {
        // Input: the preferences made with no arguments. Expected: the map at 0.85 and the window fill at full
        // opacity. Why: a new install has never had a slider moved, so it starts on the look the panel has today.
        #expect(MiniScreenPreferences().mapOpacity == 0.85)
        #expect(MiniScreenPreferences().windowOpacity == 1)
    }

    @Test("the two opacities are part of the preferences, so each one is felt in equality")
    func opacitiesTakePartInEquality() {
        // Input: the preferences made with no arguments, the same made with every value spelled out, and two
        // preferences that differ in one opacity only. Expected: the first two equal, and each of the other two
        // unequal to them. Why: a save writes both opacities back, so a change of either must be seen by anything
        // that compares a saved set with a held one.
        let spelledOut = MiniScreenPreferences(
            isEnabled: true, side: .right, width: 260, isShown: true, mapOpacity: 0.85, windowOpacity: 1)
        #expect(MiniScreenPreferences() == spelledOut)
        #expect(MiniScreenPreferences(mapOpacity: 0.5) != spelledOut)
        #expect(MiniScreenPreferences(windowOpacity: 0.6) != spelledOut)
    }

    @Test("nothing stored decodes to both opacity defaults, with the four older settings as they were")
    func nothingStoredDecodesToTheOpacityDefaults() {
        // Input: no stored value for any setting. Expected: both opacities at their defaults. Why: the two new
        // settings must read as they do today when no key of theirs exists yet.
        let decoded = MiniScreenPreferences.decoded(storedEnabled: nil, storedSide: nil, storedWidth: nil)
        #expect(decoded.mapOpacity == 0.85)
        #expect(decoded.windowOpacity == 1)
    }

    @Test("stored opacities are read as stored, and the other four settings keep their defaults")
    func storedOpacitiesAreReadAsStored() {
        // Input: the map stored at 0.5 and the window at 0.7, and nothing else stored. Expected: 0.5 and 0.7, with
        // the mini screen on, on the right, 260 points wide and shown. Why: each setting is saved and read on its own,
        // so a user who moves one slider keeps the other three settings as they were.
        let decoded = MiniScreenPreferences.decoded(
            storedEnabled: nil, storedSide: nil, storedWidth: nil, storedMapOpacity: 0.5,
            storedWindowOpacity: 0.7)
        #expect(decoded.mapOpacity == 0.5)
        #expect(decoded.windowOpacity == 0.7)
        #expect(decoded.isEnabled == true)
        #expect(decoded.side == .right)
        #expect(decoded.width == 260)
        #expect(decoded.isShown == true)
    }

    @Test("a stored opacity that is off a step or out of range decodes to the nearest allowed step")
    func storedOpacityOffAStepDecodesToTheNearestStep() {
        // Input: the map stored at 0.83 and the window at 9. Expected: 0.85 and 1. Why: a hand-edited value has
        // no tick under it on the slider, so the reading moves it to the nearest allowed step instead of handing
        // the panel a fraction the scale does not offer.
        let decoded = MiniScreenPreferences.decoded(
            storedEnabled: nil, storedSide: nil, storedWidth: nil,
            storedMapOpacity: 0.83, storedWindowOpacity: 9)
        #expect(decoded.mapOpacity == 0.85)
        #expect(decoded.windowOpacity == 1)
    }

    @Test("one stored opacity leaves the other at its default")
    func oneStoredOpacityLeavesTheOtherAlone() {
        // Input: only the map opacity stored, then only the window opacity. Expected: the stored value kept and
        // the other one at its default. Why: the two settings are saved apart, so moving one slider must not move
        // the other one for the user.
        let mapOnly = MiniScreenPreferences.decoded(
            storedEnabled: nil, storedSide: nil, storedWidth: nil, storedMapOpacity: 0.5)
        let windowOnly = MiniScreenPreferences.decoded(
            storedEnabled: nil, storedSide: nil, storedWidth: nil, storedWindowOpacity: 0.7)
        #expect(mapOnly.mapOpacity == 0.5)
        #expect(mapOnly.windowOpacity == 1)
        #expect(windowOnly.mapOpacity == 0.85)
        #expect(windowOnly.windowOpacity == 0.7)
    }
}
