import Testing

@testable import TouchbaraCore

/// The press guard of the bar. `refusal` answers, for one press, whether the press may act and, when it may not, which
/// rule refused it. It joins the app rule (`AppPressRule.allows`) and the typing rule (`AppPressRule.allowsTyping`), so
/// these tables need no window, no key event and no running app. Touchbara's process id is 4242 in every row.
@Suite("Press guard")
struct PressGuardTests {
    /// Touchbara's own process id, which every row passes as the own process.
    static let ownProcessID: Int32 = 4242

    /// Chrome, a regular app in process 7.
    static let chrome = FrontApp(bundleID: "com.google.Chrome", processID: 7)
    /// Safari, a regular app in process 8.
    static let safari = FrontApp(bundleID: "com.apple.Safari", processID: 8)
    /// Touchbara itself, in its own process, carrying the bundle id it has.
    static let touchbara = FrontApp(bundleID: "dev.touchbara.app", processID: ownProcessID)
    /// Spotlight, an accessory app in process 9: a known process that is not an app of its own.
    static let spotlight = FrontApp(bundleID: "com.apple.Spotlight", processID: 9, isRegular: false)
    /// A regular app that carries no bundle id, in process 11.
    static let anonymous = FrontApp(bundleID: nil, processID: 11)

    /// One row of the press table: whether the press types text, the bundle id the button is for (nil when it has no
    /// target), the app in front (nil when it is unknown), and the refusal the guard must give (nil when the press
    /// may act).
    struct PressRow: CustomStringConvertible {
        let isTyping: Bool
        let target: String?
        let frontmost: FrontApp?
        let expected: PressRefusal?

        /// The row as text, so that a failing expectation names the inputs it failed on.
        var description: String {
            "typing \(isTyping), target \(String(describing: target)), front \(String(describing: frontmost)), "
                + "expected \(String(describing: expected))"
        }
    }

    /// The press table. The groups of each row explain the case they cover.
    static let rows: [PressRow] = [
        // A key of a group has no target, so it acts whatever app is in front, Touchbara and no app included.
        PressRow(isTyping: false, target: nil, frontmost: nil, expected: nil),
        PressRow(isTyping: false, target: nil, frontmost: touchbara, expected: nil),
        PressRow(isTyping: false, target: nil, frontmost: safari, expected: nil),
        // A press of an app view acts only while the app it is for is in front, and is refused in every other case.
        PressRow(isTyping: false, target: "com.google.Chrome", frontmost: chrome, expected: nil),
        PressRow(isTyping: false, target: "com.google.Chrome", frontmost: safari, expected: .wrongApp),
        PressRow(isTyping: false, target: "com.google.Chrome", frontmost: nil, expected: .wrongApp),
        PressRow(isTyping: false, target: "com.google.Chrome", frontmost: anonymous, expected: .wrongApp),
        PressRow(isTyping: false, target: "com.google.Chrome", frontmost: touchbara, expected: .wrongApp),
        PressRow(isTyping: false, target: "com.google.Chrome", frontmost: spotlight, expected: .wrongApp),
        // An empty target names no app, so no app in front matches it.
        PressRow(isTyping: false, target: "", frontmost: chrome, expected: .wrongApp),
        // Typed text goes to any known process other than Touchbara, a launcher included.
        PressRow(isTyping: true, target: nil, frontmost: safari, expected: nil),
        PressRow(isTyping: true, target: nil, frontmost: spotlight, expected: nil),
        // Typed text is refused while Touchbara is in front (its Settings, a rename field, an alert), and while no
        // app can be named: a process id that is not positive names no process.
        PressRow(isTyping: true, target: nil, frontmost: touchbara, expected: .typingBlocked),
        PressRow(isTyping: true, target: nil, frontmost: nil, expected: .typingBlocked),
        PressRow(
            isTyping: true, target: nil, frontmost: FrontApp(bundleID: "com.apple.Safari", processID: -1),
            expected: .typingBlocked),
        // Typed text for one app: the app check comes first, and a matching app still leaves the typing check to
        // decide.
        PressRow(isTyping: true, target: "com.google.Chrome", frontmost: chrome, expected: nil),
        PressRow(isTyping: true, target: "com.google.Chrome", frontmost: safari, expected: .wrongApp),
        PressRow(isTyping: true, target: "com.google.Chrome", frontmost: nil, expected: .wrongApp),
        PressRow(isTyping: true, target: "com.google.Chrome", frontmost: touchbara, expected: .wrongApp),
        PressRow(
            isTyping: true, target: "com.google.Chrome",
            frontmost: FrontApp(bundleID: "com.google.Chrome", processID: ownProcessID),
            expected: .typingBlocked)
    ]

    /// Input: each row of `rows`: whether the press types, the bundle id it is for, the app in front and Touchbara's
    /// process id. Expected: the guard refuses the press exactly as the row says, and gives nil when the press may act.
    /// Why: a key or word of an app view goes only to its own app, typed text never reaches Touchbara or a process that
    /// cannot be named, and a key of a group, which has no target, is not guarded by the app.
    @Test("the press guard refuses a press exactly as the table says", arguments: PressGuardTests.rows)
    func refusalFollowsTheTable(_ row: PressRow) {
        let refusal = PressGuard.refusal(
            isTyping: row.isTyping, target: row.target, frontmost: row.frontmost,
            ownProcessID: PressGuardTests.ownProcessID)
        #expect(refusal == row.expected, "\(row)")
    }

    /// Input: a targeted press of Chrome while Chrome is in front, and the same press once Touchbara is in front.
    /// Expected: the first is allowed and the second is refused as a wrong app, with nothing else in the answer.
    /// Why: the refusal the dispatcher logs must name the rule that refused the press, and never its key or text.
    @Test("a refused press names the rule that refused it and nothing else")
    func refusalNamesOnlyTheRule() {
        let allowed = PressGuard.refusal(
            isTyping: false, target: "com.google.Chrome", frontmost: PressGuardTests.chrome,
            ownProcessID: PressGuardTests.ownProcessID)
        let refused = PressGuard.refusal(
            isTyping: false, target: "com.google.Chrome", frontmost: PressGuardTests.touchbara,
            ownProcessID: PressGuardTests.ownProcessID)
        #expect(allowed == nil, "Chrome in front lets its own press through")
        #expect(refused == .wrongApp, "Touchbara in front refuses a Chrome press as a wrong app")
    }
}
