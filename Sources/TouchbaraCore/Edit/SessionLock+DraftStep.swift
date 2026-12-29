/// What the Functions tab's draft does at each step of the lock. The lock decides when. For an event,
/// `draftStep(after:holdsSession:tabShown:)` gives the lock the event ends in and the one action the draft performs,
/// and the controller takes both from that one function, so the draft and the lock cannot drift apart.
extension SessionLock {
    /// What the draft must do after an event. The draft performs it and nothing more.
    public enum DraftAction: Equatable, Sendable {
        /// Nothing to do.
        case nothing
        /// Load the session from the file.
        case load
        /// Drop the session the draft holds, without writing anything.
        case unload
        /// Drop the session the draft holds, then load it again, so the load takes the group Edit Bar shows and not
        /// the group the draft showed before Edit Bar.
        case unloadThenLoad
    }

    /// The answer of the draft to an event: the lock after the event, whether the draft is frozen in that lock, and
    /// the one action the draft must perform now.
    public struct DraftStep: Equatable, Sendable {
        /// The lock after the event.
        public let lock: SessionLock
        /// The one action the draft must perform now.
        public let action: DraftAction

        /// The draft is frozen exactly while Edit Bar holds the file, and a frozen draft takes no edit, save or revert.
        public var frozen: Bool {
            lock.tabIsReadOnly
        }
    }

    /// The draft's answer to `event`. `holdsSession` says whether the draft holds a session when the event arrives,
    /// and `tabShown` whether the Functions tab is on screen. The lock is the one `after(_:)` gives, except that a
    /// shown tab which reloads when Edit Bar ends ends `.tabClean`, since it loads the file again and holds that
    /// session as clean.
    public func draftStep(after event: Event, holdsSession: Bool, tabShown: Bool) -> DraftStep {
        let step = after(event)
        switch step.tabAction {
        case .none:
            return DraftStep(lock: step.lock, action: .nothing)
        case .load:
            return DraftStep(lock: step.lock, action: .load)
        case .reload:
            guard tabShown else {
                return DraftStep(lock: step.lock, action: .unload)
            }
            return DraftStep(lock: .tabClean, action: .unloadThenLoad)
        case .goReadOnly:
            // The read-only tab keeps the session it holds, so its lists stay as they were, greyed. It loads one only
            // when it holds none.
            return DraftStep(lock: step.lock, action: holdsSession ? .nothing : .load)
        }
    }
}
