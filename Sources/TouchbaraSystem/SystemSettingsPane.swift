import Foundation

/// The System Settings panes that Touchbara opens, by their privacy anchor.
public enum SystemSettingsPane {
    /// The Security and Privacy pane that opens at `anchor`, for example `Privacy_Accessibility`.
    public static func url(_ anchor: String) -> URL {
        URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)")!
    }
}
