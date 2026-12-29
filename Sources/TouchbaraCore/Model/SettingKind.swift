/// Whether a setting is a continuous level (a slider) or an on/off flag (a toggle).
public enum SettingKind: Equatable, Sendable {
    case level
    case flag
}
