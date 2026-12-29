import Testing

@testable import TouchbaraCore

/// The press rule for a list of target apps, which a macro uses as its Works in list. `allows(targets:frontmost:)`
/// decides whether a press may send its keys to the app in front. An empty list means any app. A list of one or more
/// bundle ids means only those apps. Like the single-target rule it fails closed: an unknown app in front refuses a
/// press that has targets, and an empty string in the list refuses it too, so a malformed entry never widens the list.
/// The rule is pure, so these tables need no running app.
@Suite("App press rule for a list of targets")
struct AppPressRuleTargetsTests {
    /// One row of the truth table: the target list, the bundle id in front (nil when it is unknown), and whether the
    /// press is allowed.
    struct TargetsRow: CustomStringConvertible {
        let targets: [String]
        let frontmost: String?
        let allowed: Bool

        /// The row as text, so that a failing expectation names the inputs it failed on.
        var description: String {
            let shownFront = frontmost.map { "\"\($0)\"" } ?? "nil"
            return "targets \(targets), frontmost \(shownFront), allowed \(allowed)"
        }
    }

    /// The truth table: one row per case, grouped by the case that each comment names.
    static let rows: [TargetsRow] = [
        // An empty list names no app, so any app in front may take the press, known or not.
        TargetsRow(targets: [], frontmost: nil, allowed: true),
        TargetsRow(targets: [], frontmost: "", allowed: true),
        TargetsRow(targets: [], frontmost: "com.apple.Safari", allowed: true),
        // One target: the press goes only to that app.
        TargetsRow(targets: ["com.apple.Safari"], frontmost: "com.apple.Safari", allowed: true),
        TargetsRow(targets: ["com.apple.Safari"], frontmost: "com.google.Chrome", allowed: false),
        // Several targets: the press goes to any one of them and to no other app.
        TargetsRow(
            targets: ["com.apple.Safari", "com.google.Chrome"], frontmost: "com.google.Chrome", allowed: true),
        TargetsRow(
            targets: ["com.apple.Safari", "com.google.Chrome"], frontmost: "com.apple.finder", allowed: false),
        // No app in front, known or not, refuses a press that has targets.
        TargetsRow(targets: ["com.apple.Safari"], frontmost: nil, allowed: false),
        TargetsRow(targets: ["com.apple.Safari"], frontmost: "", allowed: false),
        // An empty string names no app, so an empty target refuses the press, even beside a real one.
        TargetsRow(targets: [""], frontmost: "", allowed: false),
        TargetsRow(targets: [""], frontmost: "com.apple.Safari", allowed: false),
        TargetsRow(targets: ["", "com.apple.Safari"], frontmost: "com.apple.Safari", allowed: false),
        // The match is exact and case-sensitive, and a longer or shorter id is another app.
        TargetsRow(targets: ["com.apple.Safari"], frontmost: "com.apple.safari", allowed: false),
        TargetsRow(
            targets: ["com.apple.Safari"], frontmost: "com.apple.SafariTechnologyPreview", allowed: false)
    ]

    /// Input: each row of the truth table: a list of target bundle ids, the bundle id in front or nil, and the
    /// expected result. Expected: the press is allowed exactly when the row says so. Why: a macro's Works in list
    /// decides which apps may take its keys, and an empty or malformed entry must never widen that list.
    @Test(
        "a press is allowed for an empty list or for an app in the list, and refused otherwise",
        arguments: AppPressRuleTargetsTests.rows)
    func allowsFollowsTheTruthTable(_ row: TargetsRow) {
        let allowed = AppPressRule.allows(targets: row.targets, frontmost: row.frontmost)
        #expect(allowed == row.allowed, "\(row)")
    }

    /// Input: each target bundle id on its own, and each app in front from a small set that includes nil and an empty
    /// string. Expected: the list rule with one target gives the same answer as the single-target rule. Why: app
    /// buttons keep the single-target rule and macros use the list, so the two must never disagree on one target.
    @Test("a list of one target gives the same answer as the single-target rule")
    func oneTargetAgreesWithTheSingleTargetRule() {
        let targets = ["com.apple.Safari", "", "x"]
        let fronts: [String?] = [nil, "", "com.apple.Safari", "com.apple.safari"]
        for target in targets {
            for front in fronts {
                let listAllows = AppPressRule.allows(targets: [target], frontmost: front)
                let singleAllows = AppPressRule.allows(target: target, frontmost: front)
                #expect(listAllows == singleAllows, "target \"\(target)\", frontmost \(front ?? "nil")")
            }
        }
    }
}
