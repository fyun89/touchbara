import Foundation
import Testing

@testable import TouchbaraCore

/// The canonical form that a macro's approval covers: the action's file form with sorted keys, and the
/// Works in list sorted and without repeats. The bytes are compared exactly, so an encoder change that would make every
/// stored approval stale fails here first.
@Suite("Macro canonical form")
struct MacroCanonicalFormTests {
    private static let terminal = "com.apple.Terminal"
    private static let vscode = "com.microsoft.VSCode"
    private static let approve = BarAction.typeText("Approve", pressReturn: true)

    /// The canonical bytes of `action` with the list `worksIn`, read as text, so that a failing expectation shows
    /// them. The form is always UTF-8 JSON, so the fallback text never shows in a passing test.
    private static func canonical(_ action: BarAction, _ worksIn: [String]) -> String {
        String(bytes: MacroCanonicalForm.bytes(of: action, worksIn: worksIn), encoding: .utf8) ?? "not UTF-8"
    }

    /// Input: Type Text "Approve" with Return, and the list VS Code then Terminal. Expected: exactly the golden text,
    /// with the action's keys in sorted order and the list sorted. Why: the golden text pins the form every stored
    /// digest is taken over.
    @Test("the canonical form of a Type Text action with Return is pinned byte for byte")
    func goldenBytesWithReturn() {
        let expected =
            #"{"action":{"pressReturn":true,"text":"Approve","type":"typeText"},"#
            + #""worksIn":["com.apple.Terminal","com.microsoft.VSCode"]}"#
        #expect(Self.canonical(Self.approve, [Self.vscode, Self.terminal]) == expected)
    }

    /// Input: Type Text "Approve" without Return, and an empty list (any app). Expected: the golden text, with no
    /// pressReturn key and an empty list. Why: an absent flag reads as false, so the form writes the flag only when it
    /// is true, and an any-app button has an empty list.
    @Test("the canonical form of a Type Text action without Return has no Return key and an empty list")
    func goldenBytesWithoutReturn() {
        let expected = #"{"action":{"text":"Approve","type":"typeText"},"worksIn":[]}"#
        #expect(Self.canonical(.typeText("Approve"), []) == expected)
    }

    /// Input: the same action with its list given in two orders. Expected: the same bytes. Why: a harmless reorder of
    /// the Works in list must not ask for a new approval.
    @Test("the order of the Works in list does not change the bytes")
    func listOrderDoesNotChangeTheBytes() {
        let first = Self.canonical(Self.approve, [Self.terminal, Self.vscode])
        let second = Self.canonical(Self.approve, [Self.vscode, Self.terminal])
        #expect(first == second)
    }

    /// Input: the list with the same app twice, and the list with that app once. Expected: the same bytes. Why: a
    /// repeated app does not change where the button works, so it must not change the approval.
    @Test("a repeated app in the Works in list does not change the bytes")
    func repeatsDoNotChangeTheBytes() {
        let twice = Self.canonical(Self.approve, [Self.terminal, Self.terminal])
        let once = Self.canonical(Self.approve, [Self.terminal])
        #expect(twice == once)
    }

    /// Input: the same text with Return set, and with Return cleared. Expected: different bytes. Why: a Return that is
    /// added is a new action that needs approval, so it must change what the approval covers.
    @Test("turning Return on or off changes the bytes")
    func returnFlagChangesTheBytes() {
        let withReturn = Self.canonical(.typeText("Approve", pressReturn: true), [])
        let withoutReturn = Self.canonical(.typeText("Approve", pressReturn: false), [])
        #expect(withReturn != withoutReturn)
    }

    /// Input: a Run Steps action with one Wait step, and the same with a second Wait step. Expected: different bytes.
    /// Why: any change to the steps changes what runs, so it must change the approval.
    @Test("any change to the steps changes the bytes")
    func stepsChangeTheBytes() {
        let one = Self.canonical(.steps([.wait(milliseconds: 300)]), [])
        let two = Self.canonical(.steps([.wait(milliseconds: 300), .wait(milliseconds: 300)]), [])
        #expect(one != two)
    }

    /// Input: the same action with the text "Approve" and with "Approve!". Expected: different bytes. Why: a changed
    /// phrase is a changed action, so it needs approval again.
    @Test("a changed text changes the bytes")
    func textChangesTheBytes() {
        let original = Self.canonical(.typeText("Approve"), [])
        let changed = Self.canonical(.typeText("Approve!"), [])
        #expect(original != changed)
    }

    /// Input: the same action with an empty list (any app) and with one app. Expected: different bytes. Why: a list
    /// that narrows or widens where the button works is a change the approval must see.
    @Test("a changed Works in list changes the bytes")
    func listChangesTheBytes() {
        let anyApp = Self.canonical(Self.approve, [])
        let oneApp = Self.canonical(Self.approve, [Self.terminal])
        #expect(anyApp != oneApp)
    }
}
