import Testing

@testable import TouchbaraCore

/// The press guard with a list of target apps and the secure input answers. The checks run in order: the app in front,
/// then the typing rule, then the secure input rule. A press that types no text is never refused for secure input,
/// because a Press Keys step types nothing. Touchbara's process id is 4242 in every row.
@Suite("Press guard with secure input")
struct PressGuardSecureInputTests {
    /// Touchbara's own process id, which every row passes as the own process.
    static let ownProcessID: Int32 = 4242

    /// Terminal, a regular app in process 21.
    static let terminal = FrontApp(bundleID: "com.apple.Terminal", processID: 21)
    /// Slack, a regular app in process 22.
    static let slack = FrontApp(bundleID: "com.tinyspeck.slackmacgap", processID: 22)
    /// Safari, a regular app in process 23, which no row lists as a target.
    static let safari = FrontApp(bundleID: "com.apple.Safari", processID: 23)
    /// Touchbara itself, in its own process.
    static let touchbara = FrontApp(bundleID: "dev.touchbara.app", processID: ownProcessID)

    /// One row of the table: whether the press types text, the target apps (empty for any app), the app in front (nil
    /// when unknown), the secure input answers, and the refusal the guard must give (nil when the press may act).
    struct Row: CustomStringConvertible {
        let isTyping: Bool
        let targets: [String]
        let frontmost: FrontApp?
        let secureEventInput: Bool
        let focused: FocusedField
        let expected: PressRefusal?

        /// The row as text, so that a failing expectation names the inputs it failed on.
        var description: String {
            "typing \(isTyping), targets \(targets), front \(String(describing: frontmost)), "
                + "secure input \(secureEventInput), focused \(focused), expected \(String(describing: expected))"
        }
    }

    /// The table. The comment above each group says what the group proves.
    static let rows: [Row] = [
        // An empty target list means any app, so a typing press in a plain field acts in any known app.
        Row(
            isTyping: true, targets: [], frontmost: terminal, secureEventInput: false, focused: .plain,
            expected: nil),
        Row(
            isTyping: true, targets: [], frontmost: terminal, secureEventInput: false, focused: .secure,
            expected: .secureInput),
        // A listed app acts, and an app that is not listed, or no app, is refused before anything else is checked.
        Row(
            isTyping: true, targets: ["com.apple.Terminal", "com.tinyspeck.slackmacgap"], frontmost: slack,
            secureEventInput: false, focused: .plain, expected: nil),
        Row(
            isTyping: true, targets: ["com.apple.Terminal", "com.tinyspeck.slackmacgap"], frontmost: safari,
            secureEventInput: false, focused: .plain, expected: .wrongApp),
        Row(
            isTyping: true, targets: ["com.apple.Terminal"], frontmost: nil,
            secureEventInput: false, focused: .plain, expected: .wrongApp),
        // An empty entry names no app, so it refuses the press even when the app in front has a matching bundle id.
        Row(
            isTyping: true, targets: [""], frontmost: terminal, secureEventInput: false, focused: .plain,
            expected: .wrongApp),
        // Touchbara and an unknown process are refused for typing before the secure input rule is asked.
        Row(
            isTyping: true, targets: [], frontmost: touchbara, secureEventInput: true, focused: .secure,
            expected: .typingBlocked),
        Row(
            isTyping: true, targets: [], frontmost: nil, secureEventInput: false, focused: .plain,
            expected: .typingBlocked),
        // The app check comes before the typing and the secure input checks, so a wrong app wins over both.
        Row(
            isTyping: true, targets: ["com.apple.Terminal"], frontmost: safari, secureEventInput: true,
            focused: .secure, expected: .wrongApp),
        Row(
            isTyping: true, targets: ["com.apple.Terminal"], frontmost: touchbara, secureEventInput: true,
            focused: .plain, expected: .wrongApp),
        // A typing press in an allowed app is refused for secure input when the flag is on, a password field has focus,
        // or the focused field cannot be read in time.
        Row(
            isTyping: true, targets: [], frontmost: terminal, secureEventInput: true, focused: .plain,
            expected: .secureInput),
        Row(
            isTyping: true, targets: [], frontmost: terminal, secureEventInput: false, focused: .unknown,
            expected: .secureInput),
        // A press that types nothing is never refused for secure input: a Press Keys step types no text.
        Row(
            isTyping: false, targets: [], frontmost: terminal, secureEventInput: true, focused: .secure,
            expected: nil),
        Row(
            isTyping: false, targets: [], frontmost: touchbara, secureEventInput: true, focused: .secure,
            expected: nil),
        // The app check still applies to a press that types nothing.
        Row(
            isTyping: false, targets: ["com.apple.Terminal"], frontmost: safari, secureEventInput: true,
            focused: .secure, expected: .wrongApp)
    ]

    /// Input: each row of the table. Expected: the guard gives the refusal the row names, or nil when the press
    /// may act. Why: the order of the checks decides which rule a refused press names, and a press that types
    /// nothing must never be refused for secure input.
    @Test("the press guard checks the app, then the typing, then the secure input, for every row")
    func answersEveryRow() {
        for row in Self.rows {
            let refusal = PressGuard.refusal(
                isTyping: row.isTyping, targets: row.targets, frontmost: row.frontmost,
                ownProcessID: Self.ownProcessID, secureEventInput: row.secureEventInput, focused: row.focused)
            #expect(refusal == row.expected, "\(row)")
        }
    }
}
