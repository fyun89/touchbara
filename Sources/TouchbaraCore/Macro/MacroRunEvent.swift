/// One fact that the runner reports to a run plan. The plan answers each event with the commands that follow
/// from it.
public enum MacroRunEvent: Equatable, Sendable {
    /// The start check ran. `allowed` is false when Accessibility or the app in front refuses the run.
    /// `processID` is the process in front, which the run remembers for every later check. A pass is also the
    /// front check of the first unit.
    case started(allowed: Bool, processID: Int32)
    /// The keystroke that the run is on is done. An address step never ends this way: it ends when its app is in
    /// front.
    case stepDone
    /// The typed piece that the run is on was posted.
    case pieceTyped
    /// The pause that the last `pace` command asked for has passed.
    case paceElapsed
    /// The process in front. The runner reports it before each unit, and on every poll while an address step
    /// waits. `bundleID` is the app's bundle id, or nil when the process has none.
    case frontProcess(processID: Int32, bundleID: String?)
    /// The runner's answer to `MacroRunCommand.resolveApp` for the step at `step`: the bundle id of the app that
    /// handles that step's address. The run never opens an address that Touchbara handles. An answer for another
    /// step changes nothing.
    case appResolved(step: Int, bundleID: String)
    /// The wait of the address step at `step` ran out before its app came to the front. The runner also reports it
    /// at once when it cannot resolve that step's app. A timeout for another step changes nothing.
    case appWaitTimedOut(step: Int)
    /// The secure check before a piece. `refused` is true when typing must not happen: secure input is on, or
    /// the focused field is a password field.
    case secureCheck(refused: Bool)
    /// The button was pressed again while the run was going.
    case pressedAgain
}

/// One command that a run plan gives the runner. The runner carries it out, then reports what it did as
/// events.
public enum MacroRunCommand: Equatable, Sendable {
    /// Asks the runner for the bundle id of the app that handles the address of the step at `step` in
    /// `MacroRunPlan.steps`. The runner answers with `appResolved` for that step, or with `appWaitTimedOut` for it
    /// when it cannot resolve the app.
    case resolveApp(step: Int)
    /// Carries out the keystroke or address step at `index` in `MacroRunPlan.steps`. An address step goes out
    /// together with its `waitForApp`.
    case runStep(index: Int)
    /// Types the piece at `index` in `MacroRunPlan.pieces`. The index counts across the whole run.
    case typePiece(index: Int)
    /// Pauses for `milliseconds`, then reports `paceElapsed`.
    case pace(milliseconds: Int)
    /// Waits up to `seconds` for the app with `bundleID` to come to the front, reporting each front process
    /// it reads.
    case waitForApp(bundleID: String, seconds: Int)
    /// Every unit of the run is done.
    case finish
    /// The run stops for this reason. Nothing more is typed or pressed.
    case stop(MacroStopReason)
}

/// Why a run stopped.
public enum MacroStopReason: Equatable, Sendable {
    /// The front process is not the one the run is checked against. Touchbara in front is another process too,
    /// and so is an address step whose app is Touchbara.
    case anotherAppInFront
    /// Secure input is on, or the focused field is a password field.
    case secureInputOrPasswordField
    /// An address step's app did not come to the front in its full wait, or the runner could not resolve the app.
    case appDidNotOpen
    /// The same button was pressed again while it ran.
    case pressedAgain
    /// The start check refused the run.
    case refusedAtStart
}

/// Where a run stands.
public enum MacroRunState: Equatable, Sendable {
    /// Made, and waiting for the start check.
    case ready
    /// Running: the checks for the unit in hand, or the app of an address step, are being read, or its command has
    /// been issued and is being carried out.
    case running
    /// An address step is out with its wait, and waits for the app with this bundle id to come to the front.
    case waitingForApp(bundleID: String)
    /// Every unit of the run is done.
    case finished
    /// The run stopped for this reason.
    case stopped(MacroStopReason)
}
