import Testing

@testable import TouchbaraCore

/// The press rule of an app view. `allows` decides whether a press may send its keys to the app
/// in front. A button with no target is always allowed; one with a target goes only to that app.
/// `allowsTyping` decides whether typed text may reach the frontmost process. Both fail closed: an
/// unknown app in front refuses a targeted press, and an unknown process in front refuses typed text.
/// The rule is pure, so these tables need no window, no key event and no running app.
@Suite("App press rule")
struct AppPressRuleTests {
    /// One row of the `allows` truth table: the target bundle id of the button (nil when the button has
    /// no target), the bundle id of the app in front (nil when it is unknown), and whether the press is
    /// allowed.
    struct AllowsRow: CustomStringConvertible {
        let target: String?
        let frontmost: String?
        let allowed: Bool

        /// The row as text, so that a failing expectation names the inputs it failed on. A string is
        /// quoted, so an empty string shows as "" and a missing one shows as nil.
        var description: String {
            "target \(AllowsRow.shown(target)), frontmost \(AllowsRow.shown(frontmost)), allowed \(allowed)"
        }

        private static func shown(_ value: String?) -> String {
            guard let value else { return "nil" }
            return "\"\(value)\""
        }
    }

    /// The `allows` truth table: one row per pairing, grouped by the case each comment names.
    static let allowsRows: [AllowsRow] = [
        // No target means no app to match: the press is allowed, even when the app in front is unknown.
        AllowsRow(target: nil, frontmost: nil, allowed: true),
        AllowsRow(target: nil, frontmost: "", allowed: true),
        AllowsRow(target: nil, frontmost: "com.apple.Safari", allowed: true),
        // A target with no app in front is refused, because the app the press is for cannot be confirmed.
        AllowsRow(target: "x", frontmost: nil, allowed: false),
        AllowsRow(target: "com.apple.Safari", frontmost: nil, allowed: false),
        AllowsRow(target: "", frontmost: nil, allowed: false),
        // An empty string names no app, so it never allows a press, on either side of the match.
        AllowsRow(target: "com.apple.Safari", frontmost: "", allowed: false),
        AllowsRow(target: "", frontmost: "", allowed: false),
        AllowsRow(target: "", frontmost: "com.apple.Safari", allowed: false),
        // The target app in front: the press is allowed.
        AllowsRow(target: "x", frontmost: "x", allowed: true),
        AllowsRow(target: "com.apple.Safari", frontmost: "com.apple.Safari", allowed: true),
        AllowsRow(target: "com.google.Chrome", frontmost: "com.google.Chrome", allowed: true),
        // Another app in front: the press is refused.
        AllowsRow(target: "x", frontmost: "y", allowed: false),
        AllowsRow(target: "com.apple.Safari", frontmost: "com.google.Chrome", allowed: false),
        // Near matches are other apps. Bundle ids match exactly, as AppPresets.preset(for:) does, so a
        // difference in case is refused.
        AllowsRow(target: "com.apple.Safari", frontmost: "com.apple.safari", allowed: false),
        AllowsRow(target: "com.apple.Safari", frontmost: "COM.APPLE.SAFARI", allowed: false),
        // A prefix is no match, either way: a longer id is another app, and so is a shorter one.
        AllowsRow(target: "com.apple.Safari", frontmost: "com.apple.SafariTechnologyPreview", allowed: false),
        AllowsRow(target: "com.apple.SafariTechnologyPreview", frontmost: "com.apple.Safari", allowed: false),
        AllowsRow(target: "com.apple", frontmost: "com.apple.Safari", allowed: false),
        // A stray space is not ignored, and an app name is not its bundle id.
        AllowsRow(target: "com.apple.Safari", frontmost: "com.apple.Safari ", allowed: false),
        AllowsRow(target: " com.apple.Safari", frontmost: "com.apple.Safari", allowed: false),
        AllowsRow(target: "Safari", frontmost: "com.apple.Safari", allowed: false)
    ]

    /// Input: each row of `allowsRows`: a target bundle id or nil, a bundle id in front or nil, and the
    /// expected result. Expected: the press is allowed exactly when the row says so. Why: a press of an
    /// app view goes only to the app its button was made for; a button with no target is tied to none.
    @Test(
        "a press is allowed into the target app, or when the button has no target, and refused otherwise",
        arguments: AppPressRuleTests.allowsRows)
    func allowsFollowsTheTruthTable(_ row: AllowsRow) {
        let allowed = AppPressRule.allows(target: row.target, frontmost: row.frontmost)
        #expect(allowed == row.allowed, "\(row)")
    }

    /// One row of the `allowsTyping` truth table: the process id of the app in front (nil when it is
    /// unknown), the process id of Touchbara, and whether typed text may be sent.
    struct TypingRow: CustomStringConvertible {
        let frontmostProcessID: Int32?
        let ownProcessID: Int32
        let allowed: Bool

        var description: String {
            let frontmost = frontmostProcessID.map { String($0) } ?? "nil"
            return "frontmost \(frontmost), own \(ownProcessID), allowed \(allowed)"
        }
    }

    /// The `allowsTyping` truth table. Touchbara's process id is 4242 in most rows.
    static let typingRows: [TypingRow] = [
        // An unknown process in front fails closed: no text is typed, whatever Touchbara's process id is.
        TypingRow(frontmostProcessID: nil, ownProcessID: 4242, allowed: false),
        TypingRow(frontmostProcessID: nil, ownProcessID: 7, allowed: false),
        // A process id that is not positive names no process, so it is unknown. AppKit reports -1 for an app
        // with no process, and pid 0 is the kernel, never a frontmost app. Both fail closed.
        TypingRow(frontmostProcessID: -1, ownProcessID: 4242, allowed: false),
        TypingRow(frontmostProcessID: 0, ownProcessID: 4242, allowed: false),
        // Touchbara in front (Settings, a rename field, an alert): the text would land in its own field.
        TypingRow(frontmostProcessID: 4242, ownProcessID: 4242, allowed: false),
        TypingRow(frontmostProcessID: 7, ownProcessID: 7, allowed: false),
        // Another process in front: the text is allowed.
        TypingRow(frontmostProcessID: 7, ownProcessID: 4242, allowed: true),
        // Process ids one away from Touchbara's belong to other processes.
        TypingRow(frontmostProcessID: 4241, ownProcessID: 4242, allowed: true),
        TypingRow(frontmostProcessID: 4243, ownProcessID: 4242, allowed: true),
        // The own id is the one passed in, not a fixed number: 4242 is another process when own is 7.
        TypingRow(frontmostProcessID: 4242, ownProcessID: 7, allowed: true)
    ]

    /// Input: each row of `typingRows`: the process id in front or nil, and Touchbara's own process id.
    /// Expected: typed text is allowed exactly when the row says so. Why: text sent to an unknown process,
    /// or to Touchbara's own field, is the leak the press rule guards against; any other process is valid.
    @Test(
        "typed text is allowed only into a known process other than Touchbara",
        arguments: AppPressRuleTests.typingRows)
    func allowsTypingFollowsTheTruthTable(_ row: TypingRow) {
        let allowed = AppPressRule.allowsTyping(
            frontmostProcessID: row.frontmostProcessID, ownProcessID: row.ownProcessID)
        #expect(allowed == row.allowed, "\(row)")
    }
}
