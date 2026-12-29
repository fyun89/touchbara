import TouchbaraCore
import TouchbaraSystem

/// The system settings that the bar's toggles and sliders show and change. Reads happen on each refresh of the controls,
/// and a read that fails shows the control disabled. Failures are kept for the menu until the next success of the same kind.
/// Main thread only.
final class SettingsService {
    private let bridge: any SettingControlling
    private(set) var readProblem: String?
    private(set) var writeProblem: String?

    /// `bridge` reads and writes the system settings. The app passes the system bridge.
    init(bridge: any SettingControlling = SystemSettingsBridge()) {
        self.bridge = bridge
    }

    /// The problem to show in the menu, write failures first.
    var problem: String? {
        writeProblem ?? readProblem
    }

    /// The current value, or nil when the device cannot do it. The control is then shown disabled.
    func value(of setting: SettingID) -> SettingValue? {
        do {
            let value = try bridge.read(setting)
            readProblem = nil
            return value
        } catch {
            readProblem = error.touchbaraMessage
            return nil
        }
    }

    /// Writes a value. A failure is kept for the menu.
    func write(_ value: SettingValue, to setting: SettingID) {
        do {
            try bridge.write(value, to: setting)
            writeProblem = nil
        } catch {
            writeProblem = error.touchbaraMessage
        }
    }
}

extension SettingsService {
    /// The on or off value of a flag setting, or nil when the setting is unavailable or is a level.
    func flag(_ setting: SettingID) -> Bool? {
        guard case .flag(let on)? = value(of: setting) else { return nil }
        return on
    }

    /// The level (0 to 1) of a level setting, or nil when the setting is unavailable or is a flag.
    func level(_ setting: SettingID) -> Double? {
        guard case .level(let level)? = value(of: setting) else { return nil }
        return level
    }
}
