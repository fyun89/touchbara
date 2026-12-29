import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("System settings writes")
struct SystemSettingsBridgeTests {
    /// Each pair is a value of the wrong kind for its setting. Each is refused before any system call is made.
    @Test("a value of the wrong kind is refused for each setting, with a message that names it")
    func wrongKindIsRefused() {
        let bridge = SystemSettingsBridge()
        let wrongPairs: [(SettingID, SettingValue)] = [
            (.outputVolume, .flag(true)),
            (.outputMute, .level(0.5)),
            (.keepDisplayAwake, .level(0.5))
        ]
        for (setting, value) in wrongPairs {
            do {
                try bridge.write(value, to: setting)
                Issue.record("a value of the wrong kind was accepted for \(setting.rawValue)")
            } catch {
                let message = String(describing: error)
                #expect(message == "Setting \(setting.rawValue) to this kind of value is not supported here")
            }
        }
    }
}
