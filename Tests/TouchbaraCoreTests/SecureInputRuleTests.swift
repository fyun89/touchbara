import Testing

@testable import TouchbaraCore

/// The secure-input rule of a typed piece. The rule takes two answers as values: whether the
/// system reports secure event input, and what the focused element of the app in front is. No key event is needed.
@Suite("Secure input rule")
struct SecureInputRuleTests {
    /// One row of the table: the secure event input answer, the focused field, and whether typing is refused.
    struct Row: CustomStringConvertible {
        let secureEventInput: Bool
        let focused: FocusedField
        let refused: Bool

        /// The row as text, so that a failing expectation names the inputs it failed on.
        var description: String {
            "secure input \(secureEventInput), focused \(focused), expected refused \(refused)"
        }
    }

    /// The table of every combination that matters. Secure input on refuses whatever the field; off, only a secure
    /// or an unknown field refuses.
    static let rows: [Row] = [
        Row(secureEventInput: false, focused: .plain, refused: false),
        Row(secureEventInput: false, focused: .secure, refused: true),
        Row(secureEventInput: false, focused: .unknown, refused: true),
        Row(secureEventInput: true, focused: .plain, refused: true),
        Row(secureEventInput: true, focused: .secure, refused: true),
        Row(secureEventInput: true, focused: .unknown, refused: true)
    ]

    /// Input: each row of the table. Expected: the rule refuses exactly when the row says. Why: typing is refused
    /// while secure input is on, while the focused field is a password field, and while the focused field cannot be
    /// read in time; in every other case it is allowed.
    @Test("typing is refused for secure input, a secure field or an unknown field, and allowed otherwise")
    func refusesExactlyTheTableRows() {
        for row in Self.rows {
            let refused = SecureInputRule.refuses(
                secureEventInput: row.secureEventInput, focused: row.focused)
            #expect(refused == row.refused, "\(row)")
        }
    }

    /// Input: secure input off and a focused element that is not secure (the answer for an app that reports no
    /// focused element). Expected: allowed. Why: typing is allowed when no focused element is reported, since
    /// the secure input answer still applies on its own.
    @Test("no focused element reported does not block typing when secure input is off")
    func noFocusedElementIsAllowed() {
        #expect(!SecureInputRule.refuses(secureEventInput: false, focused: .plain))
    }

    /// Input: secure input off and a focused field whose read timed out. Expected: refused. Why: a timed-out read
    /// counts as an unknown field, and an unknown field refuses, so a hung app never receives typed text.
    @Test("a focused field whose read timed out is refused")
    func timedOutReadIsRefused() {
        #expect(SecureInputRule.refuses(secureEventInput: false, focused: .unknown))
    }

    /// Input: secure input on and a plain focused field, as a Terminal with Secure Keyboard Entry gives. Expected:
    /// refused. Why: the setting covers the whole window, whatever field has focus, so the flag alone must refuse.
    @Test("secure input on refuses typing even into a plain field")
    func secureInputRefusesEvenAPlainField() {
        #expect(SecureInputRule.refuses(secureEventInput: true, focused: .plain))
    }
}
