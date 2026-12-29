import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The fingerprint of a macro button: the SHA-256 of its canonical form, as 64 lowercase hex digits. An approval
/// stores this text, and the press compares it with the fingerprint of the action as it is now.
@Suite("Macro fingerprint")
struct MacroFingerprintTests {
    private static let terminal = "com.apple.Terminal"
    private static let vscode = "com.microsoft.VSCode"
    private static let approve = BarAction.typeText("Approve", pressReturn: true)

    /// Input: the bytes of the text "abc". Expected: ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad,
    /// the standard SHA-256 of "abc". Why: the digest is the standard one, so any SHA-256 tool can check a stored
    /// approval, and a wrong hash would fail every approval at once.
    @Test("the digest of abc is the standard SHA-256 of abc")
    func sha256OfAbc() {
        let expected = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        #expect(MacroFingerprint.sha256Hex(Data("abc".utf8)) == expected)
    }

    /// Input: the same bytes hashed twice. Expected: equal digests. Why: an unchanged action must match the approval
    /// recorded for it, or the user would be asked again for no reason.
    @Test("equal bytes give equal digests")
    func equalBytesGiveEqualDigests() {
        let bytes = Data("the same text".utf8)
        #expect(MacroFingerprint.sha256Hex(bytes) == MacroFingerprint.sha256Hex(bytes))
    }

    /// Input: the bytes "abc" and "abd", which differ in one byte. Expected: different digests. Why: a one-character
    /// change must change the fingerprint, or an edited action would keep the old approval.
    @Test("one changed byte gives a different digest")
    func changedBytesGiveADifferentDigest() {
        let original = MacroFingerprint.sha256Hex(Data("abc".utf8))
        #expect(original != MacroFingerprint.sha256Hex(Data("abd".utf8)))
    }

    /// Input: the digest of the text "abc". Expected: 64 characters, each a lowercase hex digit. Why: the stored record
    /// keeps a fixed-size lowercase text, so a stored digest always compares equal to a new one for the same bytes.
    @Test("a digest is 64 lowercase hex digits")
    func digestIsSixtyFourLowercaseHexDigits() {
        let digest = MacroFingerprint.sha256Hex(Data("abc".utf8))
        #expect(digest.count == 64)
        #expect(digest.allSatisfy { $0.isHexDigit && !$0.isUppercase })
    }

    /// Input: the approve action with the list VS Code then Terminal, and the same action with the list Terminal then
    /// VS Code. Expected: the same digest. Why: a reordered Works in list does not change where the button works, so
    /// it must keep the approval.
    @Test("a reordered Works in list gives the same digest")
    func reorderedListGivesTheSameDigest() {
        let first = MacroFingerprint.digest(of: Self.approve, worksIn: [Self.vscode, Self.terminal])
        let second = MacroFingerprint.digest(of: Self.approve, worksIn: [Self.terminal, Self.vscode])
        #expect(first == second)
    }

    /// Input: a Type Text action with Return, and the same text with Return cleared. Expected: different digests. Why:
    /// turning Return on is a new action that runs keys, so it needs its own approval.
    @Test("turning Return on changes the digest")
    func returnFlagChangesTheDigest() {
        let plain = MacroFingerprint.digest(of: .typeText("Approve"), worksIn: [])
        #expect(MacroFingerprint.digest(of: Self.approve, worksIn: []) != plain)
    }

    /// Input: the approve action for any app, and the same action for Terminal only. Expected: different digests.
    /// Why: a narrowed or widened list changes where the button works, so it needs its own approval.
    @Test("a changed Works in list changes the digest")
    func changedListChangesTheDigest() {
        let anyApp = MacroFingerprint.digest(of: Self.approve, worksIn: [])
        #expect(MacroFingerprint.digest(of: Self.approve, worksIn: [Self.terminal]) != anyApp)
    }

    /// Input: the approve action with the list Terminal. Expected: its digest equals the SHA-256 of the canonical
    /// bytes of the same action and list. Why: the fingerprint is built from the canonical form and nothing else, so
    /// the Core rule and the System store agree on what an approval covers.
    @Test("the digest of an action is the SHA-256 of its canonical bytes")
    func digestIsTheHashOfTheCanonicalBytes() {
        let bytes = MacroCanonicalForm.bytes(of: Self.approve, worksIn: [Self.terminal])
        let expected = MacroFingerprint.sha256Hex(bytes)
        #expect(MacroFingerprint.digest(of: Self.approve, worksIn: [Self.terminal]) == expected)
    }
}
