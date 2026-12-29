import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// An approval with the digest made of `digit` repeated, a fixed size, and the given time.
private func sampleApproval(_ digit: Character, at stamp: Date) -> ScriptApproval {
    ScriptApproval(sha256: String(repeating: digit, count: 64), size: 1_024, modificationDate: stamp)
}

/// The switch and the approvals in local preferences. The store takes an in-memory fake in place of
/// UserDefaults, so no test reads or writes the real preferences.
@Suite("The script switch and approvals in local preferences")
struct UserDefaultsScriptApprovalStoreTests {
    /// Input: new preferences, read first, then the switch turned on (control). Expected: off on new preferences,
    /// and on once it is set. Why: script buttons are off until the user turns them on, so a new install
    /// runs no script.
    @Test("on new preferences the switch is off, and it can be turned on")
    func switchIsOffOnNewPreferences() {
        let store = UserDefaultsScriptApprovalStore(defaults: InMemoryScriptPreferences())
        #expect(store.scriptButtonsEnabled == false)
        store.scriptButtonsEnabled = true
        #expect(store.scriptButtonsEnabled, "the control: the switch reads back on")
    }

    /// Input: the switch turned on and then off, each read back by a new store on the same preferences, as after a
    /// relaunch. Expected: on, then off. Why: the switch is in local preferences, so it survives a restart.
    @Test("the switch is kept across a new store on the same preferences")
    func switchSurvivesARelaunch() {
        let defaults = InMemoryScriptPreferences()
        UserDefaultsScriptApprovalStore(defaults: defaults).scriptButtonsEnabled = true
        #expect(UserDefaultsScriptApprovalStore(defaults: defaults).scriptButtonsEnabled)
        UserDefaultsScriptApprovalStore(defaults: defaults).scriptButtonsEnabled = false
        #expect(UserDefaultsScriptApprovalStore(defaults: defaults).scriptButtonsEnabled == false)
    }

    /// Input: an approval stored for "/scripts/deploy.sh", read back by a new store, and the same store asked about
    /// "/scripts/other.sh" (control: the stored path). Expected: the approval comes back equal for its own path and
    /// nil for the other. Why: an approval belongs to one path, and survives a restart.
    @Test("an approval is kept across a new store, and is keyed by its path")
    func approvalSurvivesARelaunchPerPath() {
        let defaults = InMemoryScriptPreferences()
        let stamp = wholeSecondNow()
        let approval = sampleApproval("1", at: stamp)
        UserDefaultsScriptApprovalStore(defaults: defaults).setApproval(
            approval, forPath: "/scripts/deploy.sh")
        let reopened = UserDefaultsScriptApprovalStore(defaults: defaults)
        #expect(reopened.approval(forPath: "/scripts/deploy.sh") == approval, "the control: kept")
        #expect(reopened.approval(forPath: "/scripts/other.sh") == nil)
    }

    /// Input: a first approval for a path, then a second one for the same path, then nil for that path. Expected:
    /// the second replaces the first, and nil removes it. Why: Add or OK on a script that was approved before replaces
    /// the old record, and removing a record leaves no approval behind.
    @Test("a second approval replaces the first, and nil removes it")
    func secondApprovalReplacesAndNilRemoves() {
        let store = UserDefaultsScriptApprovalStore(defaults: InMemoryScriptPreferences())
        let path = "/scripts/deploy.sh"
        let stamp = wholeSecondNow()
        store.setApproval(sampleApproval("1", at: stamp), forPath: path)
        store.setApproval(sampleApproval("2", at: stamp), forPath: path)
        #expect(
            store.approval(forPath: path) == sampleApproval("2", at: stamp),
            "the second replaces the first")
        store.setApproval(nil, forPath: path)
        #expect(store.approval(forPath: path) == nil, "nil removes the approval")
    }

    /// Input: damaged bytes stored under the approvals key, read for a path (expected: no approval), then a valid
    /// approval written through the store (control: read back). Expected: the damaged record reads as no approval,
    /// and the valid one is kept. Why: a damaged record must refuse; it must never approve a script by accident
    /// (fail closed).
    @Test("damaged stored approvals read as no approval")
    func damagedRecordReadsAsNoApproval() {
        let path = "/scripts/deploy.sh"
        let defaults = InMemoryScriptPreferences()
        defaults.set(Data("not a record".utf8), forKey: UserDefaultsScriptApprovalStore.approvalsKey)
        let store = UserDefaultsScriptApprovalStore(defaults: defaults)
        #expect(store.approval(forPath: path) == nil)
        let approval = sampleApproval("3", at: wholeSecondNow())
        store.setApproval(approval, forPath: path)
        #expect(store.approval(forPath: path) == approval, "the control: a valid approval reads back")
    }

    /// Input: the switch and an approval written through a store on in-memory preferences (control: the switch is
    /// read back from those preferences). Expected: the switch and the approvals sit under the store's own keys, in
    /// the preferences the store was given. Why: a relaunch reads them back only if the store keeps them under the
    /// keys it reads.
    @Test("the store keeps the switch and the approvals under its own keys in the preferences it was given")
    func storeKeepsItsValuesUnderItsOwnKeys() {
        let defaults = InMemoryScriptPreferences()
        let store = UserDefaultsScriptApprovalStore(defaults: defaults)
        store.scriptButtonsEnabled = true
        store.setApproval(sampleApproval("4", at: wholeSecondNow()), forPath: "/scripts/deploy.sh")
        #expect(
            defaults.bool(forKey: UserDefaultsScriptApprovalStore.switchKey),
            "the control: the switch is stored under its key")
        #expect(defaults.data(forKey: UserDefaultsScriptApprovalStore.approvalsKey) != nil)
    }
}
