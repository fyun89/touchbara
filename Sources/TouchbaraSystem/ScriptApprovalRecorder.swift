import Dispatch
import Foundation
import TouchbaraCore

/// Records the approval Add or OK gives a script. The file is read and hashed on a background queue,
/// and the approval is decided and written on the main actor, through the store. Only a Run Script button records one.
@MainActor
public final class ScriptApprovalRecorder {
    private let inspector: ScriptFileInspector
    private let store: any ScriptApprovalStore

    public init(inspector: ScriptFileInspector, store: any ScriptApprovalStore) {
        self.inspector = inspector
        self.store = store
    }

    /// Add or OK for `type` at `path`. Only a Run Script button reads the file, and any other kind calls `completion`
    /// with nil at once. For a script, `completion` is called once, on the main actor, with the approval written, or
    /// nil when the file could not be read, is not one the bar could run, or `isStillWanted` is false once the read
    /// ends. The switch is never touched here.
    public func approve(
        type: ButtonType, path: String, isStillWanted: @escaping @MainActor () -> Bool,
        completion: @escaping @MainActor (ScriptApproval?) -> Void
    ) {
        guard type == .runScript else {
            completion(nil)
            return
        }
        DispatchQueue.global(qos: .userInitiated).async(
            execute: Self.readingWork(inspector: inspector, path: path) { [self] facts in
                Task { @MainActor in
                    completion(
                        self.record(type: type, path: path, facts: facts, isStillWanted: isStillWanted))
                }
            })
    }

    /// Decides the approval from the facts of the read and writes it through the store, on the main actor. Nothing is
    /// written unless `isStillWanted` holds: only a sheet still waiting for Add or OK approves a file.
    private func record(
        type: ButtonType, path: String, facts: ScriptFileFacts?, isStillWanted: @MainActor () -> Bool
    ) -> ScriptApproval? {
        guard isStillWanted() else { return nil }
        guard let facts, let write = ScriptApprovalPlan.write(for: type, path: path, facts: facts) else {
            return nil
        }
        store.setApproval(write.approval, forPath: write.path)
        return write.approval
    }

    /// Builds the background block of one read. It is made in a nonisolated function, so the block is not isolated to
    /// the main actor, and the block holds the inspector, which is not Sendable, so it is a work item, as in
    /// `ScriptRunner`. The facts are passed to `report`, which hops back to the main actor.
    nonisolated private static func readingWork(
        inspector: ScriptFileInspector, path: String,
        report: @escaping @Sendable (ScriptFileFacts?) -> Void
    ) -> DispatchWorkItem {
        DispatchWorkItem(qos: .userInitiated) {
            report(try? inspector.pressFacts(atPath: path))
        }
    }
}
