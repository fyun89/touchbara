/// Turns the system Touch Bar mirror on and off.
///
/// The previous status is saved before the mirror status is set. A saved value is never overwritten while it
/// exists. Leaving (also at quit) and recovering at launch restore the saved value and clear it. Nothing is
/// restored when nothing was saved, so a status this app did not set is never touched.
public final class MirrorController {
    private let status: TouchBarStatusProviding
    private let store: MirrorStatusStoring
    private let mirrorStatus: Int

    public init(status: TouchBarStatusProviding, store: MirrorStatusStoring, mirrorStatus: Int = 2) {
        self.status = status
        self.store = store
        self.mirrorStatus = mirrorStatus
    }

    /// Saves the previous status (only when none is saved yet), then sets the mirror status. The status is read once,
    /// so the saved value and the check below are the same read. Main thread only, like the other Core controllers.
    public func enter() throws {
        let current = status.readStatus()
        if try store.load() == nil {
            try store.save(current)
        }
        if current != mirrorStatus {
            status.setStatus(mirrorStatus)
        }
    }

    /// Restores the saved status and clears the store. Does nothing when nothing is saved.
    public func leave() throws {
        guard let saved = try store.load() else { return }
        status.setStatus(saved)
        try store.clear()
    }

    /// At launch: a saved status means the last run ended in the mirror (for example after a crash), so it is
    /// restored the same way as leaving.
    public func recoverLeftover() throws {
        try leave()
    }
}
