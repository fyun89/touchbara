import ApplicationServices
import Foundation

/// Accessibility permission: the check, the system prompt, and the System Settings pane that lists it.
public enum AccessibilityPermission {
    /// Whether this process is trusted for Accessibility.
    public static var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    /// Shows the system prompt that lists Touchbara under Accessibility. Returns the trust state at the time of the call.
    @discardableResult
    public static func requestWithPrompt() -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    /// The System Settings pane for Accessibility.
    public static let settingsURL = SystemSettingsPane.url("Privacy_Accessibility")
}
