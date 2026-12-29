import Foundation
import Testing

@testable import TouchbaraCore

/// The approval rule of macro buttons: Type Text with Return, and every Run Steps button,
/// run only after the user approved the action as it is now. The digests here are the canonical text itself, so
/// the rule is tested without a hash; the System layer takes the real digest.
@Suite("Macro approval rule")
struct MacroApprovalRuleTests {
    private static let terminal = "com.apple.Terminal"
    private static let vscode = "com.microsoft.VSCode"
    private static let safari = "com.apple.Safari"
    private static let approve = BarAction.typeText("Approve", pressReturn: true)

    /// An in-memory approval store: the digest recorded for each button id.
    final class InMemoryStore: MacroApprovalStore {
        private var digests: [String: String] = [:]

        func approvedDigest(forButtonID buttonID: String) -> String? {
            digests[buttonID]
        }

        func setApprovedDigest(_ digest: String?, forButtonID buttonID: String) {
            digests[buttonID] = digest
        }
    }

    /// The text that stands in for the digest of `action` with the list `worksIn`: its canonical bytes as text.
    private static func digest(_ action: BarAction, _ worksIn: [String]) -> String {
        String(bytes: MacroCanonicalForm.bytes(of: action, worksIn: worksIn), encoding: .utf8) ?? "not UTF-8"
    }

    /// One row of the table: a name for the action, the action, and whether it needs an approval before it runs.
    struct Row: CustomStringConvertible {
        let name: String
        let action: BarAction
        let needsApproval: Bool

        /// The row as text, so that a failing expectation names the action it failed on.
        var description: String {
            "\(name), expected needs approval \(needsApproval)"
        }
    }

    /// The table. Type Text needs an approval only with Return, and every Run Steps button needs one; no other action
    /// of a button needs one.
    static let rows: [Row] = [
        Row(name: "Type Text without Return", action: .typeText("Approve"), needsApproval: false),
        Row(name: "Type Text with Return", action: approve, needsApproval: true),
        Row(
            name: "Run Steps with one Wait step", action: .steps([.wait(milliseconds: 300)]),
            needsApproval: true),
        Row(name: "a keystroke", action: .keystroke(keyCode: 36, modifiers: []), needsApproval: false),
        Row(
            name: "an app file", action: .openURL(URL(fileURLWithPath: "/Applications/Safari.app")),
            needsApproval: false),
        Row(name: "a script", action: .runScript(path: "/usr/local/bin/deploy.sh"), needsApproval: false),
        Row(
            name: "an app command", action: .appCommand(button: "app.herdr.split-right"), needsApproval: false
        )
    ]

    /// Input: each row of the table. Expected: the rule says an approval is needed exactly when the row says.
    /// Why: the
    /// approval gates only the actions that can press Return or run several steps.
    @Test("only Type Text with Return and Run Steps need an approval")
    func needsApprovalTable() {
        for row in Self.rows {
            #expect(MacroApprovalRule.needsApproval(row.action) == row.needsApproval, "\(row)")
        }
    }

    /// Input: a Type Text action without Return, with no stored approval and a digest that matches nothing. Expected:
    /// the press may run. Why: the presets' typing, and any text that does not press Return, runs without an approval.
    @Test("a Type Text action without Return runs without any approval")
    func typeTextWithoutReturnRunsUnapproved() {
        let allowed = MacroApprovalRule.allowsRun(
            .typeText("Approve"), storedDigest: nil, currentDigest: "anything")
        #expect(allowed)
    }

    /// Input: a Type Text action with Return, first with no stored digest, then with a digest that differs, then
    /// with one that matches. Expected: refused, refused, allowed. Why: an action that presses Return runs only
    /// on a matching approval.
    @Test("a Type Text action with Return runs only when the stored digest matches")
    func typeTextWithReturnNeedsAMatchingDigest() {
        let current = Self.digest(Self.approve, [Self.terminal])
        #expect(!MacroApprovalRule.allowsRun(Self.approve, storedDigest: nil, currentDigest: current))
        #expect(!MacroApprovalRule.allowsRun(Self.approve, storedDigest: "older", currentDigest: current))
        #expect(MacroApprovalRule.allowsRun(Self.approve, storedDigest: current, currentDigest: current))
    }

    /// Input: a Run Steps action with a stored digest that matches, and one with no stored digest. Expected: allowed,
    /// then refused. Why: every Run Steps button needs an approval, so none runs on its own.
    @Test("a Run Steps button runs only when the stored digest matches")
    func runStepsNeedAMatchingDigest() {
        let steps = BarAction.steps([.wait(milliseconds: 300)])
        let current = Self.digest(steps, [])
        #expect(MacroApprovalRule.allowsRun(steps, storedDigest: current, currentDigest: current))
        #expect(!MacroApprovalRule.allowsRun(steps, storedDigest: nil, currentDigest: current))
    }

    /// Input: an approved Type Text button, changed in four ways in turn: its list gets a third app, its list
    /// is reordered, its text changes, and its approval is cleared. Expected: the reorder keeps the approval, and
    /// the other three refuse the press until the user approves it again. Why: a harmless reorder must not ask
    /// again, while a widened list, a changed text or a cleared record must.
    @Test("an approval holds through a reorder and is lost by any other change")
    func approvalFollowsTheButtonAsItChanges() {
        let store = InMemoryStore()
        let approved = [Self.terminal, Self.vscode]
        store.setApprovedDigest(Self.digest(Self.approve, approved), forButtonID: "approve")

        func allowed(_ action: BarAction, _ worksIn: [String]) -> Bool {
            MacroApprovalRule.allowsRun(
                action, storedDigest: store.approvedDigest(forButtonID: "approve"),
                currentDigest: Self.digest(action, worksIn))
        }

        #expect(allowed(Self.approve, approved))
        #expect(allowed(Self.approve, [Self.vscode, Self.terminal]))
        #expect(!allowed(Self.approve, [Self.terminal, Self.vscode, Self.safari]))
        #expect(!allowed(.typeText("Approve!", pressReturn: true), approved))
        store.setApprovedDigest(nil, forButtonID: "approve")
        #expect(!allowed(Self.approve, approved))
    }

    /// Input: an approval recorded for the button "approve", then the store read for the button "other". Expected: no
    /// approval for "other". Why: an approval belongs to one button, so approving one never approves another.
    @Test("an approval belongs to the button it was recorded for")
    func anApprovalBelongsToItsButton() {
        let store = InMemoryStore()
        store.setApprovedDigest(Self.digest(Self.approve, []), forButtonID: "approve")
        #expect(store.approvedDigest(forButtonID: "other") == nil)
    }
}
