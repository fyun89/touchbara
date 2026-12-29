import Foundation

/// Whether the window nudger is on. It is stored in the user defaults and is on until the user turns it off.
enum NudgerPreference {
    private static let key = "windowNudgerEnabled"

    /// Registers the default. Call once at launch.
    static func register() {
        UserDefaults.standard.register(defaults: [key: true])
    }

    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: key) }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}
