/// Stops the mini screen when the Mac sleeps, the screens sleep, the session resigns, or the screen locks, and starts it
/// again on wake or unlock. Neither call changes the saved setting, so a mini screen the user turned off stays off.
/// The pause keeps two records. The stop record: a second suspend does nothing until a resume, and a resume with no
/// earlier suspend starts nothing. The lock record: while the session is locked, a wake starts nothing, so the
/// mini screen is not shown under the lock screen. Only `unlock()` clears the lock record. Main thread only.
public final class MiniScreenSessionPause {
    private let stopMiniScreen: () -> Void
    private let startMiniScreen: () -> Void
    private var isSuspended = false
    private var isLocked = false

    /// `stopMiniScreen` stops the mini screen, and `startMiniScreen` starts it again with the saved setting.
    public init(stopMiniScreen: @escaping () -> Void, startMiniScreen: @escaping () -> Void) {
        self.stopMiniScreen = stopMiniScreen
        self.startMiniScreen = startMiniScreen
    }

    /// The Mac is about to sleep, or the screens slept. The first call stops the mini screen and keeps the record. Later
    /// calls do nothing until `resume()`.
    public func suspend() {
        guard !isSuspended else { return }
        isSuspended = true
        stopMiniScreen()
    }

    /// The Mac or the screens woke. Starts the mini screen only when `suspend()` stopped it and the session is not locked.
    /// While locked, it does nothing and keeps the stop record for `unlock()`.
    public func resume() {
        guard isSuspended, !isLocked else { return }
        isSuspended = false
        startMiniScreen()
    }

    /// The screen locked, or the session resigned (a lock or a fast user switch). Stops the mini screen as `suspend()`
    /// does, and sets the lock record so that a wake does not start it under the lock screen.
    public func lock() {
        isLocked = true
        suspend()
    }

    /// The screen unlocked, or the session became active. Clears the lock record, then does what `resume()` does.
    public func unlock() {
        isLocked = false
        resume()
    }
}
