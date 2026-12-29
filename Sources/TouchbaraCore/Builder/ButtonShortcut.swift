/// A keyboard shortcut recorded for a Send Shortcut button: the key code and the modifiers
/// held with the key.
public struct ButtonShortcut: Equatable, Sendable {
    /// The key code, as the keystroke action stores it.
    public let keyCode: UInt16
    /// The modifiers held with the key.
    public let modifiers: Set<KeyModifier>

    public init(keyCode: UInt16, modifiers: Set<KeyModifier>) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }
}
