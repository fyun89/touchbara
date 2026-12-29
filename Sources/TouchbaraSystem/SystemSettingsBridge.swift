import TouchbaraCore

/// Implements Core's `SettingControlling` for the three settings: output volume, output mute and keep display awake.
/// A read returns nil when the device cannot do it, so the control is shown disabled. A write whose value does not
/// match the setting's kind throws `unsupported`.
public final class SystemSettingsBridge: SettingControlling {
    private let keepAwake: KeepAwakeControl

    public init(keepAwake: KeepAwakeControl = KeepAwakeControl()) {
        self.keepAwake = keepAwake
    }

    public func read(_ setting: SettingID) throws -> SettingValue? {
        switch setting {
        case .outputVolume:
            return try AudioOutputControl.volume().map { SettingValue.level($0) }
        case .outputMute:
            return try AudioOutputControl.isMuted().map { SettingValue.flag($0) }
        case .keepDisplayAwake:
            return .flag(keepAwake.isOn)
        }
    }

    public func write(_ value: SettingValue, to setting: SettingID) throws {
        switch (setting, value) {
        case (.outputVolume, .level(let level)):
            try AudioOutputControl.setVolume(level)
        case (.outputMute, .flag(let muted)):
            try AudioOutputControl.setMuted(muted)
        case (.keepDisplayAwake, .flag(let on)):
            try keepAwake.set(on)
        case (.outputVolume, .flag), (.outputMute, .level), (.keepDisplayAwake, .level):
            throw SystemError.unsupported("Setting \(setting.rawValue) to this kind of value")
        }
    }
}
