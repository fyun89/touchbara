import Foundation

/// Why the return timer stands still. A temporary view waits a whole policy after the last one ends, so
/// several can be held at once and only the last of them ending starts the countdown again.
public enum ReturnPause: Hashable, Sendable {
    /// The pointer is on the bar.
    case pointer
    /// A finger is on a slider.
    case slider
    /// fn is held.
    case fn
    /// The Edit Bar is open.
    case editing
    /// The group picker is open.
    case picker
}

/// What a press did to the view on screen. The timer only reports, and the caller then acts on the result.
public enum ReturnOutcome: Equatable, Sendable {
    /// The view stays on screen: the press only restarted the countdown.
    case stay
    /// The view goes back to the main view now.
    case returnToMain
}

/// What the countdown line under the pin shows. `ReturnTimer.countdown(at:)` is the only thing that builds
/// one.
public struct ReturnCountdown: Equatable, Sendable {
    /// The share of the return time left, from 0 for none to 1 for the whole policy.
    public let fraction: Double
    /// The seconds until the timer runs out.
    public let secondsLeft: TimeInterval
    /// Whether the line moves. False while a pause holds the timer, where the line is full and still.
    public let isMoving: Bool
}

/// The auto-return clock of one temporary view, which is any view that is not the main view. A value type
/// with no clock of its own: the caller passes the second it means to every call, so the same timer gives the
/// same answers in a test and on screen.
public struct ReturnTimer: Equatable, Sendable {
    /// The settings the clock runs with: the seconds to wait and what a counted press does.
    public private(set) var policy: ReturnPolicy
    /// The second the clock runs out, or nil while a pause holds it and while the clock is not running.
    private var deadline: TimeInterval?
    /// The counted presses since the last start, restart or stop.
    private var countedClicks = 0
    /// Whether the clock runs.
    private var running = false
    /// The reasons the clock stands still now. They outlive `stop()`, since the pointer is still on the bar
    /// after the view went back.
    public private(set) var pauses: Set<ReturnPause> = []

    /// Builds a clock that is not running and holds `policy`. A view returns only once the caller starts it,
    /// so a timer nothing started holds the view for ever.
    public init(policy: ReturnPolicy = ReturnPolicy()) {
        self.policy = policy
    }

    /// Whether the clock runs. False for a timer nothing started, for one `stop()` cleared, and for the
    /// `.off` policy, which never returns a view on its own.
    public var isRunning: Bool { running }

    /// The seconds the policy waits, as a time interval.
    private var policySeconds: TimeInterval {
        TimeInterval(policy.seconds)
    }

    /// Starts the countdown at `now`: running, with no counted press and a deadline a policy away. A timer
    /// that already runs keeps its deadline and its counted presses, so a second start cannot push the return
    /// further away, and a policy that never returns does not start at all.
    public mutating func start(at now: TimeInterval) {
        guard !running, policy.returnsAutomatically else { return }
        countedClicks = 0
        running = true
        restart(at: now)
    }

    /// Ends the run: not running, no counted presses and no deadline. The pauses stay as they are, since the
    /// pointer can still be on the bar after the view went back.
    public mutating func stop() {
        running = false
        deadline = nil
        countedClicks = 0
    }

    /// Stores `policy` and acts on a running clock: a policy that never returns stops the timer at once, and
    /// any other starts it again in full, since the settings a user picks take a whole new wait to act. A
    /// timer that is not running only stores the policy, and the clock starts on the next `start`.
    public mutating func setPolicy(_ policy: ReturnPolicy, at now: TimeInterval) {
        self.policy = policy
        guard running else { return }
        guard policy.returnsAutomatically else {
            stop()
            return
        }
        countedClicks = 0
        restart(at: now)
    }

    /// What a press did. A press on a clock that is not running changes nothing and stays. On a running clock
    /// a counted press counts and sends the view back once the counted presses reach the click limit; every
    /// other press only restarts the countdown. The press acts first and the caller then goes back.
    @discardableResult
    public mutating func press(counted: Bool, at now: TimeInterval) -> ReturnOutcome {
        guard running else { return .stay }
        if count(counted) {
            stop()
            return .returnToMain
        }
        restart(at: now)
        return .stay
    }

    /// Sets whether `reason` holds the clock. While any pause is set a running clock stands still: it has no
    /// deadline, it never runs out, and it keeps its counted presses. When the last pause ends the countdown
    /// starts again in full. Pausing a clock that is not running only records the reason.
    public mutating func setPaused(_ reason: ReturnPause, _ paused: Bool, at now: TimeInterval) {
        let wasPaused = !pauses.isEmpty
        record(reason, paused: paused)
        // A pause that begins or ends moves the deadline of a running clock: it is cleared while any pause is
        // set, and set again in full once the last one ends. A clock that is not running only records it.
        guard running, wasPaused || !pauses.isEmpty else { return }
        restart(at: now)
    }

    /// The finger left a slider: the `.slider` pause ends and the release is one counted press. A slider
    /// counts once, when the finger leaves it and not when it touches, so the countdown starts again in full
    /// from the release.
    @discardableResult
    public mutating func releaseSlider(at now: TimeInterval) -> ReturnOutcome {
        setPaused(.slider, false, at: now)
        return press(counted: true, at: now)
    }

    /// Whether the countdown has run out: running, held by no pause, and `now` at or past the deadline.
    public func hasExpired(at now: TimeInterval) -> Bool {
        guard running, let deadline else { return false }
        return now >= deadline
    }

    /// What the countdown line shows, or nil while the clock is not running. While a pause holds the clock
    /// the line is full, as long as the whole policy and still; otherwise it is the time left of the
    /// deadline, kept at zero once the timer has run out.
    public func countdown(at now: TimeInterval) -> ReturnCountdown? {
        guard running else { return nil }
        guard let deadline else {
            return ReturnCountdown(fraction: 1, secondsLeft: policySeconds, isMoving: false)
        }
        let left = max(0, deadline - now)
        return ReturnCountdown(fraction: share(left), secondsLeft: left, isMoving: true)
    }

    /// Adds one for a counted press and answers whether the counted presses have reached the click limit,
    /// which is the press that sends the view back. An uncounted press, such as the switch or the pin, does
    /// not count at all, and a policy with no click limit never returns on a press.
    private mutating func count(_ counted: Bool) -> Bool {
        guard counted else { return false }
        countedClicks += 1
        guard let limit = policy.clickLimit else { return false }
        return countedClicks >= limit
    }

    /// Records `reason` in `pauses`: added when `paused` is true and removed when it is false.
    private mutating func record(_ reason: ReturnPause, paused: Bool) {
        if paused {
            pauses.insert(reason)
        } else {
            pauses.remove(reason)
        }
    }

    /// The one home of the deadline rule: the deadline is `now` plus the seconds of the policy, and it is not
    /// set at all while a pause holds the clock.
    private mutating func restart(at now: TimeInterval) {
        deadline = pauses.isEmpty ? now + policySeconds : nil
    }

    /// What a pause left of the countdown: the share of the policy that is still to come, kept inside 0 to
    /// 1. A policy of no seconds at all has no time to share, so the line is full.
    private func share(_ left: TimeInterval) -> Double {
        guard policySeconds > 0 else { return 1 }
        return min(1, max(0, left / policySeconds))
    }
}
