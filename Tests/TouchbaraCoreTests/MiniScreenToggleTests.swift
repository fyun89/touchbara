import Testing

@testable import TouchbaraCore

@Suite("Mini screen on or off toggle")
struct MiniScreenToggleTests {
    @Test("an on mini screen turns off and keeps its side, width and panel state")
    func onTurnsOffAndKeepsTheRest() {
        // Input: on, on the left, 300 points wide, with the panel hidden. Expected: off, with the left
        // side, the 300 points and the hidden panel unchanged. A save writes all four values, so the
        // other three must come through the toggle.
        let start = MiniScreenPreferences(isEnabled: true, side: .left, width: 300, isShown: false)
        let expected = MiniScreenPreferences(isEnabled: false, side: .left, width: 300, isShown: false)
        #expect(start.toggledEnabled() == expected)
    }

    @Test("an off mini screen turns on and keeps its other settings")
    func offTurnsOnAndKeepsTheRest() {
        // Input: off, on the right, 260 points wide, with the panel shown. Expected: on, with the rest
        // unchanged.
        let start = MiniScreenPreferences(isEnabled: false, side: .right, width: 260, isShown: true)
        let expected = MiniScreenPreferences(isEnabled: true, side: .right, width: 260, isShown: true)
        #expect(start.toggledEnabled() == expected)
    }

    @Test("toggling twice gives back the starting preferences")
    func twoTogglesRestoreTheStart() {
        // Input: on, on the left, 180 points wide, with the panel hidden. Expected: the same value
        // after two toggles.
        let start = MiniScreenPreferences(isEnabled: true, side: .left, width: 180, isShown: false)
        #expect(start.toggledEnabled().toggledEnabled() == start)
    }

    @Test("a mini screen with nothing stored is on, so its first toggle turns it off")
    func firstToggleFromTheDefault() {
        // Input: no stored value for the enabled setting, which is on by default. Expected: off after
        // one toggle, so the first click on the menu row turns a new install's mini screen off.
        let decoded = MiniScreenPreferences.decoded(storedEnabled: nil, storedSide: nil, storedWidth: nil)
        #expect(decoded.toggledEnabled().isEnabled == false)
    }
}
