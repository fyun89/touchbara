import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// An in-memory stand-in for UserDefaults, so no test reads or writes the real preferences.
private final class InMemoryMiniScreenDefaults: MiniScreenDefaults {
    private var values: [String: Any] = [:]

    func object(forKey key: String) -> Any? {
        values[key]
    }

    func set(_ value: Any?, forKey key: String) {
        values[key] = value
    }
}

/// The mini screen's three settings in local preferences. The store takes an in-memory fake in place of UserDefaults.
@Suite("The mini screen preferences in local preferences")
struct UserDefaultsMiniScreenStoreTests {
    @Test("on new preferences the mini screen is on, on the right, and 260 points wide")
    func newPreferencesAreTheDefaults() {
        // Input: empty preferences, read through a new store. Expected: the defaults, so a key that is absent is on.
        let store = UserDefaultsMiniScreenStore(defaults: InMemoryMiniScreenDefaults())
        #expect(store.load() == MiniScreenPreferences())
    }

    @Test("a stored off stays off, also for a new store on the same preferences")
    func storedOffSurvivesARelaunch() {
        // Input: the mini screen saved as off, then read by a new store on the same preferences, as after a relaunch.
        // Expected: still off.
        let defaults = InMemoryMiniScreenDefaults()
        UserDefaultsMiniScreenStore(defaults: defaults).save(MiniScreenPreferences(isEnabled: false))
        #expect(UserDefaultsMiniScreenStore(defaults: defaults).load().isEnabled == false)
    }

    @Test("the three values are stored under their three keys")
    func valuesAreStoredUnderTheirKeys() {
        // Input: preferences that are off, on the left and 300 points wide, saved. Expected: the flag under
        // miniScreenEnabled, the text Left under miniScreenSide, and the width under miniScreenWidth.
        let defaults = InMemoryMiniScreenDefaults()
        let preferences = MiniScreenPreferences(isEnabled: false, side: .left, width: 300)
        UserDefaultsMiniScreenStore(defaults: defaults).save(preferences)
        #expect(defaults.object(forKey: "miniScreenEnabled") as? Bool == false)
        #expect(defaults.object(forKey: "miniScreenSide") as? String == "Left")
        #expect(defaults.object(forKey: "miniScreenWidth") as? Double == 300)
    }

    @Test("the saved preferences read back unchanged from a new store")
    func savedPreferencesRoundTrip() {
        // Input: preferences that are off, on the left and 300 points wide, saved, then read by a new store.
        // Expected: the same three values.
        let defaults = InMemoryMiniScreenDefaults()
        let saved = MiniScreenPreferences(isEnabled: false, side: .left, width: 300)
        UserDefaultsMiniScreenStore(defaults: defaults).save(saved)
        #expect(UserDefaultsMiniScreenStore(defaults: defaults).load() == saved)
    }

    @Test("side text that is not a side is read as Right")
    func invalidStoredSideIsRight() {
        // Input: the side key holding the text "sideways". Expected: the right side.
        let defaults = InMemoryMiniScreenDefaults()
        defaults.set("sideways", forKey: UserDefaultsMiniScreenStore.sideKey)
        #expect(UserDefaultsMiniScreenStore(defaults: defaults).load().side == .right)
    }

    @Test("a stored width is kept, and the layout clamps it to the display")
    func storedWidthIsKeptAndClamped() {
        // Input: a stored width of 5 000 points, read by the store, then clamped on the 1736 point display. Expected:
        // the store returns 5 000, and the clamp gives 868, half the display.
        let defaults = InMemoryMiniScreenDefaults()
        defaults.set(5_000.0, forKey: UserDefaultsMiniScreenStore.widthKey)
        let width = UserDefaultsMiniScreenStore(defaults: defaults).load().width
        #expect(width == 5_000)
        #expect(MiniScreenSizing.clampedWidth(width, displayWidth: 1736) == 868)
    }

    @Test("a panel hidden by the user reads back hidden from a new store, as after a relaunch")
    func hiddenPanelSurvivesARelaunch() {
        // Input: the panel hidden, with the mini screen on, on the left and 300 points wide, saved, then read by a new
        // store on the same preferences, as after a relaunch. Expected: the same four values, the panel still hidden.
        let defaults = InMemoryMiniScreenDefaults()
        let saved = MiniScreenPreferences(isEnabled: true, side: .left, width: 300, isShown: false)
        UserDefaultsMiniScreenStore(defaults: defaults).save(saved)
        #expect(UserDefaultsMiniScreenStore(defaults: defaults).load() == saved)
    }

    @Test("the shown setting is stored under the miniScreenShown key")
    func shownSettingIsStoredUnderItsKey() {
        // Input: the panel hidden, saved. Expected: false under miniScreenShown, the key text the store reads back.
        let defaults = InMemoryMiniScreenDefaults()
        UserDefaultsMiniScreenStore(defaults: defaults).save(MiniScreenPreferences(isShown: false))
        #expect(defaults.object(forKey: "miniScreenShown") as? Bool == false)
    }

    @Test("a shown key that is absent reads as shown, for values saved before the setting existed")
    func absentShownKeyReadsAsShown() {
        // Input: the enabled, side and width keys stored, and no shown key, as an earlier version saved them.
        // Expected: the panel shown, with the three stored values read as stored.
        let defaults = InMemoryMiniScreenDefaults()
        defaults.set(true, forKey: UserDefaultsMiniScreenStore.enabledKey)
        defaults.set("Left", forKey: UserDefaultsMiniScreenStore.sideKey)
        defaults.set(300.0, forKey: UserDefaultsMiniScreenStore.widthKey)
        let loaded = UserDefaultsMiniScreenStore(defaults: defaults).load()
        #expect(loaded.isShown == true)
        #expect(loaded.side == .left)
        #expect(loaded.width == 300)
    }

    @Test("a shown value of the wrong type is read as absent, so the panel is shown")
    func wrongTypeShownValueIsShown() {
        // Input: the shown key holding the text "no". Expected: shown, because a value of the wrong type reads
        // as absent.
        let defaults = InMemoryMiniScreenDefaults()
        defaults.set("no", forKey: UserDefaultsMiniScreenStore.shownKey)
        #expect(UserDefaultsMiniScreenStore(defaults: defaults).load().isShown == true)
    }
}
