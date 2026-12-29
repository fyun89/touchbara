import CoreGraphics

/// Keeps the bar's row reserved in the Dock's rect. The app reads the Dock's rect, calls `tick` about every 0.2 seconds
/// with it, and calls `restoreOnQuit` when it quits. Core runs no timers. Main thread only: the app calls it from the
/// main run loop.
public final class ReservationController {
    private let provider: DockRectProviding
    private let store: ReservationStoring
    private let barHeight: CGFloat
    /// The error from the first refused Dock write. Once set, reserving stops for the rest of the session.
    private var refusal: Error?

    public init(provider: DockRectProviding, store: ReservationStoring, barHeight: CGFloat) {
        self.provider = provider
        self.store = store
        self.barHeight = barHeight
    }

    /// Plans and carries out one step for `current`, the Dock's rect as the caller just read it. `barHeight` is the
    /// bar's real height for this step, or nil to use the height the controller was built with. Returns the record in
    /// force afterwards, or nil when there is none. A failed store throws and leaves the Dock alone. A refused Dock
    /// write throws, and every later call throws the same error without planning or writing, so the saved record
    /// stays in place for the next launch.
    @discardableResult
    public func tick(
        current: DockRect, environment: DockEnvironment, barHeight: CGFloat? = nil
    ) throws -> ReservationRecord? {
        if let refusal { throw refusal }
        let record = try store.load()
        let step = ReservationPlanner.plan(
            current: current, record: record, barHeight: barHeight ?? self.barHeight,
            environment: environment)
        return try carryOut(step, saved: record)
    }

    /// Puts the Dock's rect back when Touchbara quits, while the bar's row is still in it (see
    /// `ReservationPlanner.rectOnQuit`). `autohide` is true while the auto-hide strip is in use, which puts back the
    /// zero-height shape on the bottom edge. When the Dock has replaced the row, the rect is left alone and the record is
    /// kept, so that the next launch does not stack a second row. A refused write throws and keeps the record.
    public func restoreOnQuit(current: DockRect, autohide: Bool = false) throws {
        guard let record = try store.load(),
            let original = ReservationPlanner.rectOnQuit(
                current: current, record: record, autohide: autohide)
        else { return }
        try provider.setRect(original)
        try store.clear()
    }

    /// `saved` is the record already on disk. A save that would write the same record again is skipped, which is
    /// the state after a crash between the save and the set. Returns the record in force after the step.
    private func carryOut(_ step: ReservationStep, saved: ReservationRecord?) throws -> ReservationRecord? {
        switch step {
        case .none:
            return saved
        case .saveAndApply(let original, let applied), .reapply(let original, let applied):
            let record = ReservationRecord(original: original, applied: applied)
            if record != saved {
                try store.save(record)
            }
            do {
                try write(applied)
            } catch {
                // A refused re-apply leaves the Dock on the previous row, so that record is saved again.
                if case .reapply = step, let saved {
                    try store.save(saved)
                }
                throw error
            }
            return record
        case .restore(let original):
            try write(original)
            try store.clear()
            return nil
        case .forget:
            try store.clear()
            return nil
        }
    }

    /// Sets the Dock's rect. A refusal is kept, so that later ticks stop at once.
    private func write(_ rect: DockRect) throws {
        do {
            try provider.setRect(rect)
        } catch {
            refusal = error
            throw error
        }
    }
}
