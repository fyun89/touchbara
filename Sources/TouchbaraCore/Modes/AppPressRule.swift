/// The press rule of an app view. A button with a target sends its keys only to the app it was made for, and
/// typed text goes only to a known process other than Touchbara itself. Both checks fail closed: an unknown app
/// in front refuses a targeted press, and an unknown process in front refuses typed text.
///
/// The rule is pure. It takes bundle ids and process ids as plain values, so it needs no window, key event or
/// running app to be tested.
public enum AppPressRule {
    /// Decides whether a press may send its keys to the app in front.
    ///
    /// A button with no target is always allowed, whatever app is in front. A button with a target is allowed
    /// only when the app in front has the same bundle id. An empty string names no app: an empty target, or an
    /// empty app in front, refuses a press that has a target.
    ///
    /// The match is exact and case-sensitive, as `AppPresets.preset(for:)` matches bundle ids.
    ///
    /// - Parameter target: the bundle id of the app the button was made for, or nil when it has no target.
    /// - Parameter frontmost: the bundle id of the app in front, or nil when it is unknown.
    /// - Returns: true when the press may go ahead, and false when it must be refused.
    public static func allows(target: String?, frontmost: String?) -> Bool {
        guard let target else { return true }
        guard !target.isEmpty, let frontmost, !frontmost.isEmpty else { return false }
        return target == frontmost
    }

    /// Decides whether a press may send its keys to the app in front when the button lists several target apps.
    ///
    /// An empty list means any app. Otherwise the press is allowed only when the app in front has a bundle id that
    /// is in the list. An empty string in the list, or an empty or unknown app in front, refuses the press, so a
    /// malformed entry can never widen the list. The match is exact and case-sensitive, as in the single-target rule.
    ///
    /// - Parameter targets: the bundle ids of the apps the button works in, or an empty list for any app.
    /// - Parameter frontmost: the bundle id of the app in front, or nil when it is unknown.
    /// - Returns: true when the press may go ahead, and false when it must be refused.
    public static func allows(targets: [String], frontmost: String?) -> Bool {
        guard !targets.isEmpty else { return true }
        guard !targets.contains(""), let frontmost, !frontmost.isEmpty else { return false }
        return targets.contains(frontmost)
    }

    /// Decides whether typed text may reach the frontmost process.
    ///
    /// Text is refused when the frontmost process is unknown, and when it is Touchbara itself, because the text
    /// would land in one of Touchbara's own fields (Settings, a rename field or an alert). Any other known
    /// process may receive it. A process id that is not positive names no process, so it is unknown.
    ///
    /// - Parameter frontmostProcessID: the process id of the app in front, or nil when it is unknown. An id
    ///   that is not positive (such as -1 or 0) is unknown too.
    /// - Parameter ownProcessID: the process id of Touchbara.
    /// - Returns: true when the text may be typed, and false when it must be refused.
    public static func allowsTyping(frontmostProcessID: Int32?, ownProcessID: Int32) -> Bool {
        guard let frontmostProcessID, frontmostProcessID > 0 else { return false }
        return frontmostProcessID != ownProcessID
    }
}
