import CoreGraphics
import Foundation

/// Screen Recording permission, which the Touch Bar picture needs.
public enum ScreenRecordingPermission {
    /// Whether this process may record the screen.
    public static var isGranted: Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Asks the system to list Touchbara under Screen Recording. The grant takes effect after a relaunch.
    @discardableResult
    public static func request() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    /// The System Settings pane for Screen Recording.
    public static let settingsURL = SystemSettingsPane.url("Privacy_ScreenCapture")
}
