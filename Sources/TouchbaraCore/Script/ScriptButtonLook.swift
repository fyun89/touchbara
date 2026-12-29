/// What a script button draws and allows on the bar. Pure: the bar asks here for each button, so the dimmed
/// state, its tooltip and the running line follow one rule.
public struct ScriptButtonLook: Equatable, Sendable {
    /// The tooltip of a script button while this account's settings cannot be read, so no script can start (fail
    /// closed). It replaces the tooltip of the state, since it is the first reason no press can run.
    public static let unavailableTooltip =
        "Script buttons can't run: Touchbara can't read this account's settings."

    /// The line a run shows at the bottom of the bar: a full line that does not move, since a run has no time to count.
    public static let runningCountdown = ReturnCountdown(fraction: 1, secondsLeft: 0, isMoving: false)

    /// The countdown line the bar draws: the full running line while a run is held, and otherwise the return countdown
    /// the bar already has, which is nil when the return timer does not run. The bar asks here at every draw,
    /// so a rebuild during a run draws the same line as the draw before it.
    public static func countdownLine(runHeld: Bool, returnCountdown: ReturnCountdown?) -> ReturnCountdown? {
        runHeld ? runningCountdown : returnCountdown
    }

    /// True when a press may start the script. A run already active does not dim the button, since a press
    /// while it runs is ignored silently.
    public let isEnabled: Bool
    /// The reason the button does nothing, or nil when it runs.
    public let tooltip: String?
    /// True while a run for the button is active, so the bar shows the running line.
    public let showsRunningLine: Bool

    public init(isEnabled: Bool, tooltip: String?, showsRunningLine: Bool) {
        self.isEnabled = isEnabled
        self.tooltip = tooltip
        self.showsRunningLine = showsRunningLine
    }

    /// The look of a script button in `state`. `environmentIsReady` is false when no environment could be built, and
    /// `isRunning` is true while a run for the button is active. A run keeps its line even after the state turns off.
    public static func make(
        state: ScriptState, environmentIsReady: Bool, isRunning: Bool
    ) -> ScriptButtonLook {
        guard environmentIsReady else {
            return ScriptButtonLook(
                isEnabled: false, tooltip: unavailableTooltip, showsRunningLine: isRunning)
        }
        return ScriptButtonLook(
            isEnabled: state == .runnable, tooltip: state.tooltip, showsRunningLine: isRunning)
    }
}
