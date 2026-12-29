/// The two config settings that decide when a temporary view, which is any view that is not the main view,
/// goes back to the main view: how long it waits and what a press counts as. The policy is a plain value: it
/// reads no clock and no view, so a policy built in code and one read from a file are the same thing.
public struct ReturnPolicy: Equatable, Sendable {
    /// The seconds a temporary view waits before the bar returns it: 5, 7, 10, 30 or 60, which is
    /// `ConfigDocument.returnSeconds`.
    public let seconds: Int
    /// What a press does on the bar: `off`, `one`, `two` or `timer`, which is `ConfigDocument.returnClicks`.
    public let clicks: ReturnClicks

    /// Builds the policy of a config file that names nothing: the default seconds and the default click
    /// setting.
    public init(
        seconds: Int = ConfigDocument.defaultReturnSeconds,
        clicks: ReturnClicks = ConfigDocument.defaultReturnClicks
    ) {
        self.seconds = seconds
        self.clicks = clicks
    }

    /// Builds the policy of `document`, which is what a loaded config file runs the timer with. Only
    /// `returnSeconds` and `returnClicks` are taken, and every other field of the file is left alone.
    public init(_ document: ConfigDocument) {
        self.init(seconds: document.returnSeconds, clicks: document.returnClicks)
    }

    /// Whether a timer runs with this policy at all. False for `.off` alone, the one setting that never
    /// returns a view on its own.
    public var returnsAutomatically: Bool { clicks != .off }

    /// The counted presses that send the view back: 1 for `.one`, 2 for `.two`, and nil for `.timer`, where
    /// only the countdown returns, and for `.off`, where nothing returns.
    public var clickLimit: Int? {
        switch clicks {
        case .one:
            return 1
        case .two:
            return 2
        case .timer, .off:
            return nil
        }
    }
}
