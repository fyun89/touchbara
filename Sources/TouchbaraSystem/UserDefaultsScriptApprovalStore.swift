import Foundation
import TouchbaraCore

/// The part of UserDefaults that the script store uses. UserDefaults conforms; the tests pass an in-memory fake, so
/// no test writes a preferences suite.
public protocol ScriptPreferences: AnyObject {
    func bool(forKey key: String) -> Bool
    func data(forKey key: String) -> Data?
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
}

extension UserDefaults: ScriptPreferences {}

/// The script switch and the approvals in the app's local preferences. They are never in
/// config.json, so a shared or imported config cannot turn them on.
public final class UserDefaultsScriptApprovalStore: ScriptApprovalStore {
    /// The key of the switch in the preferences.
    public static let switchKey = "scriptButtonsEnabled"
    /// The key of the approvals in the preferences: one JSON object holding a record per script path.
    public static let approvalsKey = "scriptApprovals"

    private let defaults: any ScriptPreferences

    public init(defaults: any ScriptPreferences) {
        self.defaults = defaults
    }

    /// The switch in Settings > Advanced. It is off until the user turns it on.
    public var scriptButtonsEnabled: Bool {
        get { defaults.bool(forKey: Self.switchKey) }
        set { defaults.set(newValue, forKey: Self.switchKey) }
    }

    /// The approval recorded for `path`, or nil when there is none, or when the stored record is damaged (fail closed).
    public func approval(forPath path: String) -> ScriptApproval? {
        storedApprovals()[path]
    }

    /// Records `approval` for `path`, replacing any earlier one. Nil removes the record.
    public func setApproval(_ approval: ScriptApproval?, forPath path: String) {
        var approvals = storedApprovals()
        approvals[path] = approval
        save(approvals)
    }

    /// The stored approvals. Nothing stored, or a record that does not decode, reads as no approvals.
    private func storedApprovals() -> [String: ScriptApproval] {
        guard let data = defaults.data(forKey: Self.approvalsKey) else { return [:] }
        return (try? JSONDecoder().decode([String: ScriptApproval].self, from: data)) ?? [:]
    }

    /// Writes the approvals, or removes the record when there are none.
    private func save(_ approvals: [String: ScriptApproval]) {
        guard !approvals.isEmpty else {
            defaults.removeObject(forKey: Self.approvalsKey)
            return
        }
        guard let data = try? JSONEncoder().encode(approvals) else {
            preconditionFailure("script approvals always encode: they hold only strings, numbers and dates")
        }
        defaults.set(data, forKey: Self.approvalsKey)
    }
}
