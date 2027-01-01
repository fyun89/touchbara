/// The click gate of the update banner. A click that comes while the updater cannot check is kept, and runs once the
/// updater can. A click that can check runs at once and keeps nothing, and a kept click runs only once. Pure: it holds
/// one flag and makes no system call. The app's notifier passes in the updater's state and runs what the gate answers.
public struct UpdateClickGate: Sendable {
    /// True while a click is kept, waiting for the updater to be able to check.
    private var kept = false

    public init() {}

    /// True when a click should start the check now. Otherwise the click is kept until the updater can check, and a
    /// later `canCheckChanged(to: true)` runs it. A click that starts the check also drops any kept click.
    public mutating func click(canCheck: Bool) -> Bool {
        guard canCheck else {
            kept = true
            return false
        }
        kept = false
        return true
    }

    /// True when a kept click should run now, because the updater can check. The kept click is cleared when it runs,
    /// so a later change to able-to-check does not run it again.
    public mutating func canCheckChanged(to canCheck: Bool) -> Bool {
        guard canCheck, kept else { return false }
        kept = false
        return true
    }
}
