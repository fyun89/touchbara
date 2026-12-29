/// Why the press guard refused a press. It names the rule that refused the press and holds nothing of the press: no
/// key, no typed text and no app name.
public enum PressRefusal: Equatable, Sendable {
    /// The button is for one app, and that app is not the one in front, or no app can be named in front.
    case wrongApp
    /// The press types text, and Touchbara itself or a process that cannot be named is in front.
    case typingBlocked
    /// The press types text, and secure event input is on, or the focused field is a password field or cannot be read.
    case secureInput
}

/// The guard every press of the bar passes before it acts. A button made for one app (a button of an app view) acts
/// only while that app is in front. A press that types text acts only while another known process is in front, and
/// only while secure input is off. The app check comes first. Pure: the apps are values, so the guard needs no window,
/// no key event and no running app.
public enum PressGuard {
    /// Decides whether a press may act.
    ///
    /// - Parameters:
    ///   - isTyping: true when the press types text.
    ///   - target: the bundle id of the app the button is for, or nil when it has no target.
    ///   - frontmost: the app in front, or nil when it is unknown.
    ///   - ownProcessID: the process id of Touchbara.
    /// - Returns: nil when the press may act, and otherwise the rule that refused it.
    public static func refusal(
        isTyping: Bool, target: String?, frontmost: FrontApp?, ownProcessID: Int32
    ) -> PressRefusal? {
        guard AppPressRule.allows(target: target, frontmost: frontmost?.bundleID) else {
            return .wrongApp
        }
        let typingAllowed = AppPressRule.allowsTyping(
            frontmostProcessID: frontmost?.processID, ownProcessID: ownProcessID)
        return isTyping && !typingAllowed ? .typingBlocked : nil
    }

    /// Decides whether a press may act when the button works in a list of apps, with the secure input answers.
    ///
    /// The checks run in this order: the app in front (`AppPressRule.allows(targets:frontmost:)`), then the typing
    /// rule, then the secure input rule (`SecureInputRule`). A press that types no text is never refused for secure
    /// input, because a Press Keys step types nothing.
    ///
    /// - Parameters:
    ///   - isTyping: true when the press types text.
    ///   - targets: the bundle ids of the apps the button works in, or an empty list for any app.
    ///   - frontmost: the app in front, or nil when it is unknown.
    ///   - ownProcessID: the process id of Touchbara.
    ///   - secureEventInput: the system's answer to whether secure event input is on.
    ///   - focused: what the focused element of the app in front is.
    /// - Returns: nil when the press may act, and otherwise the rule that refused it.
    public static func refusal(
        isTyping: Bool, targets: [String], frontmost: FrontApp?, ownProcessID: Int32,
        secureEventInput: Bool, focused: FocusedField
    ) -> PressRefusal? {
        guard AppPressRule.allows(targets: targets, frontmost: frontmost?.bundleID) else {
            return .wrongApp
        }
        guard isTyping else {
            return nil
        }
        let typingAllowed = AppPressRule.allowsTyping(
            frontmostProcessID: frontmost?.processID, ownProcessID: ownProcessID)
        guard typingAllowed else {
            return .typingBlocked
        }
        return SecureInputRule.refuses(secureEventInput: secureEventInput, focused: focused)
            ? .secureInput : nil
    }
}
