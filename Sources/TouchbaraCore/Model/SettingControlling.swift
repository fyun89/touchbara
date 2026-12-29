/// Reads and writes system settings. The system layer implements it (output volume, output mute, keep display awake).
public protocol SettingControlling: AnyObject {
    /// The current value, or nil when the device does not support the setting (its control is shown disabled).
    func read(_ setting: SettingID) throws -> SettingValue?
    func write(_ value: SettingValue, to setting: SettingID) throws
}
