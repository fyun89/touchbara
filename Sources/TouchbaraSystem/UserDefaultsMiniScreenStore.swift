import Foundation
import TouchbaraCore
import os

/// The part of UserDefaults the mini screen store uses. UserDefaults conforms; the tests pass an in-memory fake, so no test
/// writes a preferences suite.
public protocol MiniScreenDefaults: AnyObject {
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
}

extension UserDefaults: MiniScreenDefaults {}

/// The mini screen's six settings in the app's local preferences, under six keys. They are never in config.json.
public final class UserDefaultsMiniScreenStore: MiniScreenPreferenceStore {
    /// The key of the on or off setting.
    public static let enabledKey = "miniScreenEnabled"
    /// The key of the shown or hidden setting of the panel.
    public static let shownKey = "miniScreenShown"
    /// The key of the side, as its text: Right or Left.
    public static let sideKey = "miniScreenSide"
    /// The key of the map's width, in points.
    public static let widthKey = "miniScreenWidth"
    /// The key of the map ground's opacity, as a fraction of the whole.
    public static let mapOpacityKey = "miniScreenMapOpacity"
    /// The key of the window fill's opacity, as a fraction of the whole.
    public static let windowOpacityKey = "miniScreenWindowOpacity"

    /// The record of the keys warned about this launch. It is static, so every store the app makes shares it: the
    /// settings row and the app each make a store that reads the same keys, and a bad value warns once per launch,
    /// not once per store.
    private static let launchWarnedKeys = WarnedKeys()

    /// The log of the mini screen's warnings: the app's subsystem, at the warning level.
    private static let logger = Logger(subsystem: "dev.touchbara.app", category: "mini screen")

    private let defaults: any MiniScreenDefaults
    /// The keys already warned about, consulted before any warning is written.
    let warnedKeys: WarnedKeys
    /// Writes one warning line: the app's log, or a test's own record of the lines.
    private let warn: (String) -> Void

    public init(defaults: any MiniScreenDefaults) {
        self.defaults = defaults
        self.warnedKeys = Self.launchWarnedKeys
        self.warn = Self.logWarning
    }

    /// A store with its own record of warned keys and its own log line, so a test sees exactly the warnings its own
    /// loads caused.
    init(defaults: any MiniScreenDefaults, warned: WarnedKeys, warn: @escaping (String) -> Void) {
        self.defaults = defaults
        self.warnedKeys = warned
        self.warn = warn
    }

    /// The saved preferences. A key that is absent takes its default, and a stored value of the wrong type
    /// reads as absent. Both opacities are read through `MiniScreenOpacity`, so a hand-edited fraction reads as
    /// the nearest step the sliders offer, and a bad opacity writes one warning per key per launch.
    public func load() -> MiniScreenPreferences {
        let storedMap = storedOpacity(Self.mapOpacityKey, drawnAs: MiniScreenOpacity.map(stored:))
        let storedWindow = storedOpacity(Self.windowOpacityKey, drawnAs: MiniScreenOpacity.window(stored:))
        return MiniScreenPreferences.decoded(
            storedEnabled: defaults.object(forKey: Self.enabledKey) as? Bool,
            storedSide: defaults.object(forKey: Self.sideKey) as? String,
            storedWidth: defaults.object(forKey: Self.widthKey) as? Double,
            storedShown: defaults.object(forKey: Self.shownKey) as? Bool,
            storedMapOpacity: storedMap,
            storedWindowOpacity: storedWindow)
    }

    /// Saves the six values under their keys, each setting on its own, so a setting no one changed keeps the
    /// value it was stored under.
    public func save(_ preferences: MiniScreenPreferences) {
        defaults.set(preferences.isEnabled, forKey: Self.enabledKey)
        defaults.set(preferences.isShown, forKey: Self.shownKey)
        defaults.set(preferences.side.rawValue, forKey: Self.sideKey)
        defaults.set(Double(preferences.width), forKey: Self.widthKey)
        defaults.set(preferences.mapOpacity, forKey: Self.mapOpacityKey)
        defaults.set(preferences.windowOpacity, forKey: Self.windowOpacityKey)
    }

    /// The number stored under an opacity key, or nil when the key is absent or holds something that is not a number.
    /// A number the panel would draw as something else (off a step, out of range or NaN) and a value of the wrong type,
    /// such as text or a Boolean, each write one warning per key per launch. An absent key is the default and writes
    /// nothing.
    private func storedOpacity(_ key: String, drawnAs drawn: (Double?) -> Double) -> Double? {
        guard let stored = defaults.object(forKey: key) else { return nil }
        guard !Self.isBoolean(stored), let number = stored as? Double else {
            warnOnce(key, "is not a number, so the default is used.")
            return nil
        }
        let drawnValue = drawn(number)
        if drawnValue != number {
            warnOnce(key, "is \(number), which is not a step the sliders offer, so \(drawnValue) is used.")
        }
        return number
    }

    /// Whether a stored value is a Boolean. UserDefaults holds a Boolean as a Core Foundation Boolean, which casts to a
    /// number as 1 or 0, so a Boolean is told apart before the number cast.
    private static func isBoolean(_ stored: Any) -> Bool {
        CFGetTypeID(stored as AnyObject) == CFBooleanGetTypeID()
    }

    /// Writes one warning for `key`, followed by `detail`, the first time this launch that the key needs one.
    private func warnOnce(_ key: String, _ detail: String) {
        guard warnedKeys.claim(key) else { return }
        warn("\(key) \(detail)")
    }

    /// Writes one line to the app's log at the warning level. The line holds the setting's name and its number, never
    /// the text of a value that is not a number.
    static func logWarning(_ line: String) {
        logger.warning("\(line, privacy: .public)")
    }
}

/// The keys whose warning has been written. A claim is one locked step, so a key is claimed once even when two stores
/// on different threads read it at the same time.
final class WarnedKeys: @unchecked Sendable {
    private let lock = NSLock()
    private var keys: Set<String> = []

    /// True the first time `key` is claimed, and false every time after that.
    func claim(_ key: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return keys.insert(key).inserted
    }
}
