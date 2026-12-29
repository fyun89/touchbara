import Foundation

/// A repeating timer on the main run loop. It calls `action` every `interval` seconds until it is invalidated or freed.
final class RepeatingTimer {
    private var timer: Timer?

    init(interval: TimeInterval, action: @escaping () -> Void) {
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            action()
        }
    }

    /// Stops the timer when the object is freed, which is how the coordinator stops it.
    deinit {
        timer?.invalidate()
    }
}
