import Testing

@testable import TouchbaraCore

@Suite("Mini screen preferences")
struct MiniScreenPreferencesTests {
    @Test("the defaults are on, on the right, and 260 points wide")
    func defaultsAreOnRightAt260() {
        // Input: the preferences made with no arguments. Expected: on, the right side, and a width of 260 points, the
        // same as the values passed in explicitly.
        #expect(MiniScreenPreferences() == MiniScreenPreferences(isEnabled: true, side: .right, width: 260))
        #expect(MiniScreenPreferences.defaultWidth == 260)
    }

    @Test("nothing stored decodes to the defaults")
    func nothingStoredGivesTheDefaults() {
        // Input: no stored value for any of the three settings. Expected: the defaults, so a new install starts on.
        let decoded = MiniScreenPreferences.decoded(storedEnabled: nil, storedSide: nil, storedWidth: nil)
        #expect(decoded == MiniScreenPreferences())
    }

    @Test("a stored off stays off")
    func storedOffStaysOff() {
        // Input: the enabled setting stored as off. Expected: off, and the other two settings keep their defaults.
        let decoded = MiniScreenPreferences.decoded(storedEnabled: false, storedSide: nil, storedWidth: nil)
        #expect(decoded.isEnabled == false)
        #expect(decoded.side == .right)
        #expect(decoded.width == 260)
    }

    @Test("a stored side of Left is read as Left")
    func storedLeftIsLeft() {
        // Input: the side stored as the text "Left". Expected: the left side.
        let decoded = MiniScreenPreferences.decoded(storedEnabled: nil, storedSide: "Left", storedWidth: nil)
        #expect(decoded.side == .left)
    }

    @Test("side text that is not a side reads as Right")
    func invalidSideTextIsRight() {
        // Input: the side stored as "sideways", and as an empty text. Expected: the right side for both, so a bad
        // value never leaves the panel with no side.
        let sideways = MiniScreenPreferences.decoded(
            storedEnabled: nil, storedSide: "sideways", storedWidth: nil)
        let empty = MiniScreenPreferences.decoded(storedEnabled: nil, storedSide: "", storedWidth: nil)
        #expect(sideways.side == .right)
        #expect(empty.side == .right)
    }

    @Test("a stored width is kept, even outside the limits, for the layout to clamp")
    func storedWidthIsKept() {
        // Input: stored widths of 5 000 and 40 points. Expected: each kept as stored. The layout clamps them when
        // it places the panel, so a width saved on a larger display still reads back as it was saved.
        #expect(
            MiniScreenPreferences.decoded(storedEnabled: nil, storedSide: nil, storedWidth: 5_000).width
                == 5_000
        )
        #expect(
            MiniScreenPreferences.decoded(storedEnabled: nil, storedSide: nil, storedWidth: 40).width == 40)
    }

    @Test("the panel is shown by default")
    func panelIsShownByDefault() {
        // Input: the preferences made with no arguments. Expected: the panel is shown, so a new install starts with the
        // map on screen.
        #expect(MiniScreenPreferences().isShown == true)
    }

    @Test("a stored hidden panel decodes to hidden, and the other settings keep their defaults")
    func storedHiddenPanelStaysHidden() {
        // Input: the shown setting stored as false, and nothing else stored. Expected: hidden, with the mini screen on, on
        // the right and 260 points wide.
        let decoded = MiniScreenPreferences.decoded(
            storedEnabled: nil, storedSide: nil, storedWidth: nil, storedShown: false)
        #expect(decoded == MiniScreenPreferences(isEnabled: true, side: .right, width: 260, isShown: false))
    }

    @Test(
        "a shown setting that is not stored decodes to shown, as for a save made before the setting existed")
    func absentShownSettingIsShown() {
        // Input: the enabled, side and width settings stored, and no shown setting. Expected: shown, so a user who
        // updates the app keeps the map on screen, with the three stored values read as stored.
        let decoded = MiniScreenPreferences.decoded(
            storedEnabled: true, storedSide: "Left", storedWidth: 300, storedShown: nil)
        #expect(decoded.isShown == true)
        #expect(decoded.side == .left)
        #expect(decoded.width == 300)
    }
}
