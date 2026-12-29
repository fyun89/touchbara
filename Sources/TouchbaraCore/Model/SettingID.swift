/// A system setting that a toggle or a slider controls. The raw value is its name in the config file.
public enum SettingID: String, Codable, CaseIterable, Sendable {
    case outputVolume
    case outputMute
    case keepDisplayAwake

    public var kind: SettingKind {
        switch self {
        case .outputVolume:
            return .level
        case .outputMute, .keepDisplayAwake:
            return .flag
        }
    }
}
