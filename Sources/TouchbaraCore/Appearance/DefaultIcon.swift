/// The icon a new button starts with, for each button type. Open App shows the app's own icon, so it names no
/// symbol. The other three types start with a preset symbol, which the icon popover can select.
public enum DefaultIcon: Equatable, Sendable {
    /// The app's own icon, the icon of the app the button opens.
    case appIcon
    /// A preset SF Symbol, by its name.
    case symbol(String)

    /// Open App: the app's own icon.
    public static let openApp = DefaultIcon.appIcon

    /// Open Website: the globe.
    public static let openWebsite = DefaultIcon.symbol("globe")

    /// Send Shortcut: the command symbol.
    public static let sendShortcut = DefaultIcon.symbol("command")

    /// Run Script: the terminal symbol.
    public static let runScript = DefaultIcon.symbol("terminal")
}
