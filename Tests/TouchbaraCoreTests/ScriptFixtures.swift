import Foundation

@testable import TouchbaraCore

/// Shared inputs for the script rule tests. `ScriptFixtures.facts()` describes a script that is present,
/// executable, small, dated `scriptModified` and starts with `#!/bin/sh`. Each test changes only the field it is about.
enum ScriptFixtures {
    /// An absolute path, the only form the builder stores.
    static let scriptPath = "/scripts/deploy.sh"
    /// The modification time of the fixture script, built from now so that no test depends on a calendar date.
    static let scriptModified = Date.now
    /// A size well under the 50 MB cap.
    static let scriptSize: Int64 = 1_024
    /// Two different SHA-256 values, in the lowercase hexadecimal form that an approval keeps.
    static let goodHash = String(repeating: "a", count: 64)
    static let otherHash = String(repeating: "b", count: 64)

    /// The facts of the fixture script. Pass `contentHash` only where a press or Add or OK computed one.
    static func facts(
        exists: Bool = true, isExecutable: Bool = true, size: Int64 = scriptSize,
        modified: Date = scriptModified, firstLine: String? = "#!/bin/sh", contentHash: String? = nil,
        resolvedPath: String? = nil
    ) -> ScriptFileFacts {
        ScriptFileFacts(
            exists: exists, isExecutable: isExecutable, size: size, modificationDate: modified,
            firstLine: firstLine, contentHash: contentHash, resolvedPath: resolvedPath)
    }

    /// The approval that Add or OK records for the fixture script.
    static func approval(
        size: Int64 = scriptSize, modified: Date = scriptModified, sha256: String = goodHash
    ) -> ScriptApproval {
        ScriptApproval(sha256: sha256, size: size, modificationDate: modified)
    }

    /// The state the rule gives for `facts` at `path`, with the given approvals and switch.
    static func state(
        _ facts: ScriptFileFacts, approvals: any ScriptApprovalStore, path: String = scriptPath,
        enabled: Bool = true
    ) -> ScriptState {
        ScriptRule.state(path: path, facts: facts, approvals: approvals, enabled: enabled)
    }
}

/// The store the rule tests use in place of UserDefaults. It keeps the switch and the approvals in
/// memory and behaves the same way: off until it is turned on, and one approval per path.
final class InMemoryScriptApprovalStore: ScriptApprovalStore {
    var scriptButtonsEnabled = false
    private var approvals: [String: ScriptApproval] = [:]

    func approval(forPath path: String) -> ScriptApproval? {
        approvals[path]
    }

    func setApproval(_ approval: ScriptApproval?, forPath path: String) {
        approvals[path] = approval
    }
}
