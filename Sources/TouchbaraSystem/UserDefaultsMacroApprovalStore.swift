import Foundation
import TouchbaraCore

/// The approved digest of each macro button, in the app's local preferences. One JSON object holds button id to
/// digest. It never holds an action's text or its Works in list, so a stored record reveals no typed phrase. A
/// damaged record reads as no approvals, so a button that needs one is refused (fail closed).
public final class UserDefaultsMacroApprovalStore: MacroApprovalStore {
    /// The key of the approvals in the preferences: one JSON object of button id to digest.
    public static let approvalsKey = "macroApprovals"

    private let defaults: any ScriptPreferences

    public init(defaults: any ScriptPreferences) {
        self.defaults = defaults
    }

    /// The digest approved for the button, or nil when none is recorded, or when the record is damaged (fail closed).
    public func approvedDigest(forButtonID buttonID: String) -> String? {
        storedDigests()[buttonID]
    }

    /// Records `digest` for the button, replacing any earlier one. Nil removes the button's approval.
    public func setApprovedDigest(_ digest: String?, forButtonID buttonID: String) {
        var digests = storedDigests()
        digests[buttonID] = digest
        save(digests)
    }

    /// The stored digests. Nothing stored, or a record that does not decode, reads as no digests.
    private func storedDigests() -> [String: String] {
        guard let data = defaults.data(forKey: Self.approvalsKey) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }

    /// Writes the digests, or removes the record when there are none.
    private func save(_ digests: [String: String]) {
        guard !digests.isEmpty else {
            defaults.removeObject(forKey: Self.approvalsKey)
            return
        }
        guard let data = try? JSONEncoder().encode(digests) else {
            preconditionFailure("macro approvals always encode: they hold only strings")
        }
        defaults.set(data, forKey: Self.approvalsKey)
    }
}
