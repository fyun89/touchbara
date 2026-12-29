import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The approved digest of each macro button, in local preferences. The store takes an in-memory fake in place of
/// UserDefaults, so no test reads or writes the real preferences.
@Suite("Macro approvals in local preferences")
struct UserDefaultsMacroApprovalStoreTests {
    private static let terminal = "com.apple.Terminal"
    private static let vscode = "com.microsoft.VSCode"
    private static let approve = BarAction.typeText("Approve", pressReturn: true)

    /// Input: a digest set for the button "approve", read for "approve" (control) and then for "other". Expected: the
    /// digest reads back for its own button and is nil for the other. Why: an approval belongs to one button, so
    /// approving one button never approves another.
    @Test("an approval is kept by button id")
    func approvalIsKeyedByButtonID() {
        let store = UserDefaultsMacroApprovalStore(defaults: InMemoryScriptPreferences())
        store.setApprovedDigest("abc", forButtonID: "approve")
        #expect(store.approvedDigest(forButtonID: "approve") == "abc", "the control: the digest reads back")
        #expect(store.approvedDigest(forButtonID: "other") == nil)
    }

    /// Input: a digest set through one store, then read by a new store on the same preferences, as after a relaunch.
    /// Expected: the digest comes back unchanged. Why: an approval must survive a restart, or every macro would ask
    /// again on each launch.
    @Test("an approval is kept across a new store on the same preferences")
    func approvalSurvivesARelaunch() {
        let defaults = InMemoryScriptPreferences()
        UserDefaultsMacroApprovalStore(defaults: defaults).setApprovedDigest("abc", forButtonID: "approve")
        let reopened = UserDefaultsMacroApprovalStore(defaults: defaults)
        #expect(reopened.approvedDigest(forButtonID: "approve") == "abc")
    }

    /// Input: a digest set for "approve", replaced by a second digest, then cleared with nil. Expected: the second
    /// digest replaces the first, and nil leaves no approval. Why: a new approval replaces the old record, and clearing
    /// a record leaves nothing behind.
    @Test("a second digest replaces the first, and nil clears it")
    func secondDigestReplacesAndNilClears() {
        let store = UserDefaultsMacroApprovalStore(defaults: InMemoryScriptPreferences())
        store.setApprovedDigest("first", forButtonID: "approve")
        store.setApprovedDigest("second", forButtonID: "approve")
        #expect(store.approvedDigest(forButtonID: "approve") == "second")
        store.setApprovedDigest(nil, forButtonID: "approve")
        #expect(store.approvedDigest(forButtonID: "approve") == nil)
    }

    /// Input: one approval set, then cleared, so that no approval is left. Expected: the approvals key is removed from
    /// the preferences. Why: an empty record must not stay behind in the preferences.
    @Test("clearing the last approval removes the record from the preferences")
    func clearingTheLastApprovalRemovesTheRecord() {
        let defaults = InMemoryScriptPreferences()
        let store = UserDefaultsMacroApprovalStore(defaults: defaults)
        store.setApprovedDigest("abc", forButtonID: "approve")
        store.setApprovedDigest(nil, forButtonID: "approve")
        #expect(defaults.data(forKey: UserDefaultsMacroApprovalStore.approvalsKey) == nil)
    }

    /// Input: a digest set for "approve" through the store. Expected: the stored record decodes as exactly one entry,
    /// button id to digest, with no other field. Why: the preferences hold button ids and digests, and nothing else.
    @Test("the stored record is a map of button id to digest and nothing else")
    func recordIsOnlyButtonIDsAndDigests() throws {
        let defaults = InMemoryScriptPreferences()
        UserDefaultsMacroApprovalStore(defaults: defaults).setApprovedDigest("abc", forButtonID: "approve")
        let record = try #require(defaults.data(forKey: UserDefaultsMacroApprovalStore.approvalsKey))
        let decoded = try JSONDecoder().decode([String: String].self, from: record)
        #expect(decoded == ["approve": "abc"])
    }

    /// Input: the digest of a Type Text action whose text is a private phrase, stored for a button. Expected: the
    /// stored record holds the digest, and the phrase appears nowhere in it. Why: the preferences keep digests and
    /// never text, so a private phrase cannot be read back out of them.
    @Test("the stored record holds the digest, and the typed phrase appears nowhere in it")
    func privatePhraseIsNotStored() throws {
        let phrase = "correct horse battery"
        let digest = MacroFingerprint.digest(
            of: .typeText(phrase, pressReturn: true), worksIn: [Self.terminal])
        let defaults = InMemoryScriptPreferences()
        UserDefaultsMacroApprovalStore(defaults: defaults).setApprovedDigest(digest, forButtonID: "approve")
        let record = try #require(defaults.data(forKey: UserDefaultsMacroApprovalStore.approvalsKey))
        let text = String(bytes: record, encoding: .utf8) ?? "not UTF-8"
        #expect(text.contains(digest), "the control: the digest is stored")
        #expect(!text.contains("correct horse"))
    }

    /// Input: damaged bytes stored under the approvals key, read for "approve" (expected: no digest), then a valid
    /// digest written through the store (control: it reads back). Expected: the damaged record reads as no approval,
    /// and the valid one is kept. Why: a damaged record must refuse the press, and must never approve one by accident.
    @Test("damaged stored approvals read as no approval")
    func damagedRecordReadsAsNoApproval() {
        let defaults = InMemoryScriptPreferences()
        defaults.set(Data("not a record".utf8), forKey: UserDefaultsMacroApprovalStore.approvalsKey)
        let store = UserDefaultsMacroApprovalStore(defaults: defaults)
        #expect(store.approvedDigest(forButtonID: "approve") == nil)
        store.setApprovedDigest("abc", forButtonID: "approve")
        #expect(
            store.approvedDigest(forButtonID: "approve") == "abc", "the control: a valid digest reads back")
    }

    /// Input: the approve action with the list Terminal and VS Code, approved through the store with its fingerprint,
    /// then checked as it is now: the same action, the same action with the list reordered, and the same action
    /// with one more app. Expected: the press is allowed for the first two and refused for the third. Why: an
    /// approval covers the action and its Works in list, and a harmless reorder must not ask again.
    @Test("an approval covers the action and its list, and a reordered list keeps it")
    func approvalCoversTheActionAndItsList() {
        let store = UserDefaultsMacroApprovalStore(defaults: InMemoryScriptPreferences())
        let approvedList = [Self.terminal, Self.vscode]
        let approved = MacroFingerprint.digest(of: Self.approve, worksIn: approvedList)
        store.setApprovedDigest(approved, forButtonID: "approve")

        func allowed(_ list: [String]) -> Bool {
            MacroApprovalRule.allowsRun(
                Self.approve, storedDigest: store.approvedDigest(forButtonID: "approve"),
                currentDigest: MacroFingerprint.digest(of: Self.approve, worksIn: list))
        }

        #expect(allowed(approvedList))
        #expect(allowed([Self.vscode, Self.terminal]))
        #expect(!allowed([Self.terminal, Self.vscode, "com.apple.Safari"]))
    }
}
