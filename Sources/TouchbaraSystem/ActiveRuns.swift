import Foundation

/// The ids with a press or a run in progress. A press claims its id on the main actor, and a run ends on a background
/// thread, so the set is locked, and a claim is one atomic step.
final class ActiveRuns: @unchecked Sendable {
    private let lock = NSLock()
    private var ids: Set<String> = []

    /// Adds `id` when no press or run holds it. Returns false, and changes nothing, when one does.
    func claim(_ id: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return ids.insert(id).inserted
    }

    func end(_ id: String) {
        lock.lock()
        defer { lock.unlock() }
        ids.remove(id)
    }

    func contains(_ id: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return ids.contains(id)
    }
}
