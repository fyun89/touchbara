/// What the focused element of the app in front is, as the accessibility read reports it.
public enum FocusedField: Equatable, Sendable {
    /// A secure text field, which holds a password (the subrole `AXSecureTextField`).
    case secure
    /// Any other focused element, and also no focused element at all. Such an answer does not block typing on its
    /// own: the secure event input answer still applies.
    case plain
    /// The read did not answer in time, so the focused field is unknown. An unknown field refuses typing.
    case unknown
}

/// The secure input rule of a typed piece. Typing is refused while secure event input is on, while the focused field
/// is a secure field, and while the focused field is unknown because its read timed out. The rule is
/// pure: both answers are values, so it needs no accessibility call.
public enum SecureInputRule {
    /// True when a typed piece must be refused.
    ///
    /// - Parameters:
    ///   - secureEventInput: the system's answer to whether secure event input is on.
    ///   - focused: what the focused element of the app in front is.
    /// - Returns: true when the typed piece must not be posted.
    public static func refuses(secureEventInput: Bool, focused: FocusedField) -> Bool {
        secureEventInput || focused == .secure || focused == .unknown
    }
}
