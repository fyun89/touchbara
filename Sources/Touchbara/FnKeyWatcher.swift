import TouchbaraSystem

/// Polls the fn key about ten times a second and reports each change. The keyboard state is read on every poll, so a
/// missed release is corrected by the next poll and cannot leave the layer stuck. The state counts as held only while
/// Accessibility is granted: without it fn never reports as held, which matches the permission text in the README.
/// Main thread only, because its timer runs on the main run loop.
final class FnKeyWatcher {
    /// Called with the new state each time fn is pressed or released.
    var onChange: ((Bool) -> Void)?
    private var timer: RepeatingTimer?
    private var held = false

    func start() {
        timer = RepeatingTimer(interval: 0.1) { [weak self] in
            self?.poll()
        }
    }

    func stop() {
        timer = nil
    }

    private func poll() {
        let now = AccessibilityPermission.isTrusted && FnKeyReader.isHeld
        guard now != held else { return }
        held = now
        onChange?(now)
    }
}
