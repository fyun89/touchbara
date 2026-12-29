/// A modifier key held during a keystroke. The raw value is its name in the config file.
public enum KeyModifier: String, Codable, CaseIterable, Sendable {
    case command
    case option
    case control
    case shift
}
