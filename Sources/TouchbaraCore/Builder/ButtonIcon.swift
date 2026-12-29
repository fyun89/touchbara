/// The icon a builder button shows. Each kind starts with its own icon until the
/// user picks one: the app's own icon for Open App, and a symbol for the other kinds
/// (`ButtonType.defaultIcon`).
public enum ButtonIcon: Equatable, Sendable {
    /// No icon: the button shows its title alone.
    case noIcon
    /// An SF Symbol by name. A symbol colour applies to this icon only.
    case symbol(String)
    /// The app's own icon, as the Open App kind shows it.
    case appIcon
    /// A picture file the builder copied into the picture folder, by its plain file name.
    case picture(String)
}
