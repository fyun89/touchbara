/// A media key. The raw value is its name in the config file.
public enum MediaKey: String, Codable, CaseIterable, Sendable {
    case playPause
    case next
    case previous
}
