/// The current value of a setting: a level from 0 to 1, or an on/off flag.
public enum SettingValue: Equatable, Sendable {
    case level(Double)
    case flag(Bool)
}
