import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// An in-memory stand-in for UserDefaults, so no test reads or writes the real preferences. It holds every stored
/// value as it was written, so a test can read a raw value back by its key and see the type the store saved.
private final class RawMiniScreenDefaults: MiniScreenDefaults {
    private var values: [String: Any] = [:]

    func object(forKey key: String) -> Any? {
        values[key]
    }

    func set(_ value: Any?, forKey key: String) {
        values[key] = value
    }
}

/// The mini screen's two opacity settings in local preferences. The store takes an in-memory fake in place of
/// UserDefaults, so no test writes a preferences suite, and the fake lets a test read a stored value back by key.
@Suite("Mini screen opacity in local preferences")
struct UserDefaultsMiniScreenStoreOpacityTests {
    @Test("the two opacities have their own two keys")
    func theOpacitiesHaveTheirKeys() {
        // Input: the two keys the store reads and writes. Expected: "miniScreenMapOpacity" and
        // "miniScreenWindowOpacity". Why: each setting has its own key, so an update that adds one does not disturb
        // the other, and a value a user hand-edited stays findable under the name it was saved under.
        #expect(UserDefaultsMiniScreenStore.mapOpacityKey == "miniScreenMapOpacity")
        #expect(UserDefaultsMiniScreenStore.windowOpacityKey == "miniScreenWindowOpacity")
    }

    @Test("empty preferences load with 0.85 for the map and full opacity for the window fill")
    func emptyPreferencesLoadWithTheOpacityDefaults() {
        // Input: empty preferences, read through a new store. Expected: the map at 0.85 and the window at 1, and
        // the whole set equal to the preferences made with no arguments. Why: a user who has never opened the
        // sliders has no key of theirs, so the panel keeps the look it has today.
        let store = UserDefaultsMiniScreenStore(defaults: RawMiniScreenDefaults())
        #expect(store.load().mapOpacity == 0.85)
        #expect(store.load().windowOpacity == 1)
        #expect(store.load() == MiniScreenPreferences())
    }

    @Test("the two opacities are stored as fractions under their keys and read back after a relaunch")
    func opacitiesAreStoredAndSurviveARelaunch() {
        // Input: the map at 0.5 and the window at 0.7, saved, then read by a new store on the same preferences.
        // Expected: 0.5 and 0.7 under their keys as Double, and both read back unchanged. Why: the panel draws the
        // stored fraction, so a fraction must be stored as a number and not as text or as a whole percent.
        let defaults = RawMiniScreenDefaults()
        let saved = MiniScreenPreferences(mapOpacity: 0.5, windowOpacity: 0.7)
        UserDefaultsMiniScreenStore(defaults: defaults).save(saved)
        #expect(defaults.object(forKey: UserDefaultsMiniScreenStore.mapOpacityKey) as? Double == 0.5)
        #expect(defaults.object(forKey: UserDefaultsMiniScreenStore.windowOpacityKey) as? Double == 0.7)
        let relaunched = UserDefaultsMiniScreenStore(defaults: defaults).load()
        #expect(relaunched.mapOpacity == 0.5)
        #expect(relaunched.windowOpacity == 0.7)
        #expect(relaunched == saved)
    }

    @Test("a stored opacity off a step loads as the nearest step")
    func storedOpacityOffAStepLoadsAsTheNearestStep() {
        // Input: the map stored at 0.83 and the window at 0.62, both off a five percent step. Expected: 0.85 and
        // 0.6. Why: a hand-edited value has no tick under it on the slider, so the reading moves it to the
        // nearest step the slider offers instead of drawing the panel at a value the user cannot set.
        let defaults = RawMiniScreenDefaults()
        defaults.set(0.83, forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        defaults.set(0.62, forKey: UserDefaultsMiniScreenStore.windowOpacityKey)
        let loaded = UserDefaultsMiniScreenStore(defaults: defaults).load()
        #expect(loaded.mapOpacity == 0.85)
        #expect(loaded.windowOpacity == 0.6)
    }

    @Test("a stored opacity out of range loads at the nearer end of the range")
    func storedOpacityOutOfRangeLoadsAtTheNearerEnd() {
        // Input: the map stored at 0.1, below the range, and the window at 5, above it. Expected: 0.3 and 1. Why:
        // a fraction outside the range has no tick and no place on the slider, so it is held to the nearer end.
        let defaults = RawMiniScreenDefaults()
        defaults.set(0.1, forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        defaults.set(5.0, forKey: UserDefaultsMiniScreenStore.windowOpacityKey)
        let loaded = UserDefaultsMiniScreenStore(defaults: defaults).load()
        #expect(loaded.mapOpacity == 0.3)
        #expect(loaded.windowOpacity == 1)
    }

    @Test("a stored opacity of the wrong type reads as absent, so the map opacity is the default")
    func storedOpacityOfTheWrongTypeIsAbsent() {
        // Input: the text "half" under the map key, and 0.7 under the window key. Expected: the map at its
        // default 0.85 and the window still at 0.7. Why: a value of the wrong type reads as absent, as for the
        // shown setting, and one bad key must not take the other setting with it.
        let defaults = RawMiniScreenDefaults()
        defaults.set("half", forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        defaults.set(0.7, forKey: UserDefaultsMiniScreenStore.windowOpacityKey)
        let loaded = UserDefaultsMiniScreenStore(defaults: defaults).load()
        #expect(loaded.mapOpacity == 0.85)
        #expect(loaded.windowOpacity == 0.7)
    }

    @Test("changing only the side keeps both opacities as they were")
    func changingOnlyTheSideKeepsTheOpacities() {
        // Input: the map at 0.5 and the window at 0.7 stored, loaded, the side changed to Left, then saved.
        // Expected: the Left side, and both opacities still stored under their keys. Why: a save writes back every
        // setting the store holds, having loaded them first, so a setting no one changed keeps its stored value.
        let defaults = RawMiniScreenDefaults()
        defaults.set(0.5, forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        defaults.set(0.7, forKey: UserDefaultsMiniScreenStore.windowOpacityKey)
        var loaded = UserDefaultsMiniScreenStore(defaults: defaults).load()
        loaded.side = .left
        UserDefaultsMiniScreenStore(defaults: defaults).save(loaded)
        #expect(UserDefaultsMiniScreenStore(defaults: defaults).load().side == .left)
        #expect(defaults.object(forKey: UserDefaultsMiniScreenStore.mapOpacityKey) as? Double == 0.5)
        #expect(defaults.object(forKey: UserDefaultsMiniScreenStore.windowOpacityKey) as? Double == 0.7)
    }
}

/// The warning lines a store wrote, in the order they went out. A test hands the store `write` as its log line, so
/// the test counts the lines its own loads caused and no other test's.
private final class WarningLines {
    private(set) var lines: [String] = []

    func write(_ line: String) {
        lines.append(line)
    }
}

/// The warning for a stored opacity that is off a step, out of range or not a number, written once per key per
/// launch. Each test passes its own record and its own log line, so no test shares a warning with another.
@Suite("Mini screen opacity warnings in local preferences")
struct MiniScreenOpacityWarningTests {
    /// A store over `defaults` that writes its warnings to `lines`, on `record`: a new record unless one is passed.
    private func makeStore(
        _ defaults: RawMiniScreenDefaults, _ lines: WarningLines, record: WarnedKeys = WarnedKeys()
    ) -> UserDefaultsMiniScreenStore {
        UserDefaultsMiniScreenStore(defaults: defaults, warned: record, warn: lines.write)
    }

    @Test("a key is claimed once, and a second claim finds it already claimed")
    func aKeyIsClaimedOnce() {
        // Input: the map key claimed twice, then the window key claimed once, on one record. Expected: true for the
        // first claim of the map key, false for the second, and true for the window key. Why: a key's warning goes
        // out only when its claim succeeds, so each key warns at most once in a launch.
        let record = WarnedKeys()
        #expect(record.claim(UserDefaultsMiniScreenStore.mapOpacityKey))
        #expect(record.claim(UserDefaultsMiniScreenStore.mapOpacityKey) == false)
        #expect(record.claim(UserDefaultsMiniScreenStore.windowOpacityKey))
    }

    @Test("a stored opacity off a step writes one warning, and a second load writes no second line")
    func offAStepWarnsOnceAcrossLoads() {
        // Input: the map stored at 0.83, which is off a step, and the store loaded twice on one record. Expected: both
        // loads draw 0.85, and exactly one line goes out, naming the key, the stored 0.83 and the 0.85 drawn. Why: the
        // coordinator reads the store at every save, so without the once-per-key record the same value warns again.
        let defaults = RawMiniScreenDefaults()
        defaults.set(0.83, forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        let lines = WarningLines()
        let store = makeStore(defaults, lines)
        #expect(store.load().mapOpacity == 0.85)
        #expect(store.load().mapOpacity == 0.85)
        let expected = "miniScreenMapOpacity is 0.83, which is not a step the sliders offer, so 0.85 is used."
        #expect(lines.lines == [expected])
    }

    @Test("a stored opacity on a step writes no warning")
    func onAStepWritesNoWarning() {
        // Input: the map at 0.5 and the window at 0.7, both on a step, loaded. Expected: both read back as stored and
        // no line goes out. Why: a value the sliders offer is what they save, so reading it back is normal.
        let defaults = RawMiniScreenDefaults()
        defaults.set(0.5, forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        defaults.set(0.7, forKey: UserDefaultsMiniScreenStore.windowOpacityKey)
        let lines = WarningLines()
        let loaded = makeStore(defaults, lines).load()
        #expect(loaded.mapOpacity == 0.5)
        #expect(loaded.windowOpacity == 0.7)
        #expect(lines.lines.isEmpty)
    }

    @Test("an absent opacity writes no warning, so a new install stays quiet")
    func anAbsentOpacityWritesNoWarning() {
        // Input: empty preferences, loaded. Expected: no line goes out, and both defaults are drawn. Why: a key the
        // user never set holds the default on purpose, so a new install must not warn about it.
        let lines = WarningLines()
        let loaded = makeStore(RawMiniScreenDefaults(), lines).load()
        #expect(loaded.mapOpacity == 0.85)
        #expect(loaded.windowOpacity == 1)
        #expect(lines.lines.isEmpty)
    }

    @Test("a stored opacity out of range writes one warning for each key that holds one")
    func outOfRangeWritesOneWarningPerKey() {
        // Input: the map stored at 0.1, below the range, and the window at 5, above it, loaded. Expected: two lines,
        // the map's first and then the window's, each naming its key, the stored number and the end of the range
        // drawn. Why: each setting has its own key, so each bad value is reported once and neither is left out.
        let defaults = RawMiniScreenDefaults()
        defaults.set(0.1, forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        defaults.set(5.0, forKey: UserDefaultsMiniScreenStore.windowOpacityKey)
        let lines = WarningLines()
        _ = makeStore(defaults, lines).load()
        let expected = [
            "miniScreenMapOpacity is 0.1, which is not a step the sliders offer, so 0.3 is used.",
            "miniScreenWindowOpacity is 5.0, which is not a step the sliders offer, so 1.0 is used."
        ]
        #expect(lines.lines == expected)
    }

    @Test("a stored opacity of the wrong type writes one warning and reads as the default")
    func wrongTypeWritesOneWarning() {
        // Input: the text "half" under the map key and 0.7 under the window key, loaded. Expected: the map reads as its
        // default 0.85, the window stays 0.7, and one line goes out for the map key saying it is not a number. Why: a
        // value of the wrong type reads as absent, and the log says why the saved text is not used.
        let defaults = RawMiniScreenDefaults()
        defaults.set("half", forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        defaults.set(0.7, forKey: UserDefaultsMiniScreenStore.windowOpacityKey)
        let lines = WarningLines()
        let loaded = makeStore(defaults, lines).load()
        #expect(loaded.mapOpacity == 0.85)
        #expect(loaded.windowOpacity == 0.7)
        #expect(lines.lines == ["miniScreenMapOpacity is not a number, so the default is used."])
    }

    @Test("NaN writes one warning and reads as the default")
    func nanWritesOneWarning() {
        // Input: NaN under the map key, loaded. Expected: the map reads as its default 0.85, and one line goes out for
        // the map key with the value written as nan. Why: NaN is a stored number with no place on a slider, so it is
        // warned about like any other value the panel cannot draw as stored.
        let defaults = RawMiniScreenDefaults()
        defaults.set(Double.nan, forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        let lines = WarningLines()
        #expect(makeStore(defaults, lines).load().mapOpacity == 0.85)
        let expected = "miniScreenMapOpacity is nan, which is not a step the sliders offer, so 0.85 is used."
        #expect(lines.lines == [expected])
    }

    @Test("a value that reads fine does not use up the key's warning, so a later bad value still warns")
    func aGoodReadKeepsTheWarningForALaterBadValue() {
        // Input: the map at 0.85, loaded; then the map changed to 0.83 in the same defaults and loaded again, on one
        // store. Expected: no line after the first load and one line after the second. Why: a key is claimed only by
        // a warning, so a value that was fine when the launch began does not stop a bad value from warning later.
        let defaults = RawMiniScreenDefaults()
        defaults.set(0.85, forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        let lines = WarningLines()
        let store = makeStore(defaults, lines)
        _ = store.load()
        #expect(lines.lines.isEmpty)
        defaults.set(0.83, forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        _ = store.load()
        #expect(lines.lines.count == 1)
    }

    @Test("stores that share one record write one warning per key for the whole launch")
    func storesSharingARecordWarnOncePerKey() {
        // Input: two stores on one record, as the settings row and the app share a launch. Both load the map at 0.83,
        // then the window is set to 0.62 and the second store loads again. Expected: two lines in all, one per key.
        // Why: the app makes more than one store, and a warning per store would repeat the same line in one launch.
        let defaults = RawMiniScreenDefaults()
        defaults.set(0.83, forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        let record = WarnedKeys()
        let lines = WarningLines()
        let settingsRow = makeStore(defaults, lines, record: record)
        let app = makeStore(defaults, lines, record: record)
        _ = settingsRow.load()
        _ = app.load()
        defaults.set(0.62, forKey: UserDefaultsMiniScreenStore.windowOpacityKey)
        _ = app.load()
        let expected = [
            "miniScreenMapOpacity is 0.83, which is not a step the sliders offer, so 0.85 is used.",
            "miniScreenWindowOpacity is 0.62, which is not a step the sliders offer, so 0.6 is used."
        ]
        #expect(lines.lines == expected)
    }

    @Test("every store the app makes shares one launch record of warned keys")
    func appStoresShareTheLaunchRecord() {
        // Input: two stores made with the app's own initializer, which takes no record and no log line. Expected: both
        // hold the same record object. Why: the settings row and the app each make a store, so the once-per-launch
        // record is one static record that all of them use, not a new record for each store.
        let defaults = RawMiniScreenDefaults()
        let first = UserDefaultsMiniScreenStore(defaults: defaults)
        let second = UserDefaultsMiniScreenStore(defaults: defaults)
        #expect(first.warnedKeys === second.warnedKeys)
    }

    @Test("a Boolean stored under an opacity key is the wrong type: the default is read, with one warning")
    func aBooleanIsTheWrongType() {
        // Input: a Boolean true stored as NSNumber under the map key, which is how UserDefaults holds a Boolean, then
        // loaded. Expected: the map reads as its default 0.85, and one line goes out saying the value is not a number.
        // Why: a Boolean can cast to a number, so without this check a hand-edited true would be read as an opacity.
        let defaults = RawMiniScreenDefaults()
        defaults.set(NSNumber(value: true), forKey: UserDefaultsMiniScreenStore.mapOpacityKey)
        let lines = WarningLines()
        #expect(makeStore(defaults, lines).load().mapOpacity == 0.85)
        #expect(lines.lines == ["miniScreenMapOpacity is not a number, so the default is used."])
    }
}
