/// The run of a macro button, a Type Text action or a Run Steps action, as a pure state machine. The runner reports
/// what it has read or done as `MacroRunEvent`s, and the plan answers with the `MacroRunCommand`s to carry out next.
/// The plan reads no clock and posts no key, so every rule of a run is tested with events alone.
///
/// The run works through units, and each unit is issued as one command. A unit is issued only after its checks have
/// passed since the unit before it completed: a front check before every unit, a secure check as well before a typed
/// piece, and the app of an address step, which must be known and must not be Touchbara. The runner reports these
/// checks whenever the plan waits for them, and it carries out each command the plan issues before it reports how
/// that command completed. So a key or a piece is never issued before its checks, an address step never runs before
/// its app is known, and a check that fails stops the run before the unit it guards. The plan asks for the app of
/// an address step by the step's index, and an answer or a timeout that names another step changes nothing, so a
/// late report never acts on the step in hand.
public struct MacroRunPlan: Equatable, Sendable {
    /// The pause between two typed pieces, in milliseconds, until a measured value replaces it.
    public static let defaultPacingMilliseconds = 0
    /// How long an address step waits for its app to come to the front, in seconds.
    public static let appWaitSeconds = 5
    /// The key code of Return on the ANSI layout.
    private static let returnKeyCode: UInt16 = 36
    /// The Return key step that a Type Text action with Press Return set ends with.
    private static let returnKeyStep = MacroStep.keystroke(keyCode: returnKeyCode, modifiers: [])

    /// The steps of the run in order. A Type Text action with Press Return set ends with a Return key step.
    public let steps: [MacroStep]
    /// The typed pieces of the run in order, so `typePiece(index:)` types `pieces[index]`.
    public let pieces: [[UInt16]]
    /// The pause between two pieces of the run, in milliseconds.
    public let pacingMilliseconds: Int
    /// Where the run stands.
    public private(set) var state = MacroRunState.ready

    /// Touchbara's own bundle id, or nil when it is not known.
    private let ownBundleID: String?
    /// The units of the run in order. Every step that the rules accept makes at least one unit.
    private let units: [MacroRunUnit]
    /// True for a Type Text action, whose progress counts typed pieces. A Run Steps action counts finished steps.
    private let countsPieces: Bool
    /// The index in `units` of the unit in hand.
    private var position = 0
    /// The process that the checks compare with: the one the run started in, or the app an address step brought
    /// forward.
    private var frontProcessID: Int32 = 0
    /// True once the front check for the unit in hand has passed.
    private var frontChecked = false
    /// True once the secure check for the piece in hand has passed.
    private var secureChecked = false
    /// Where the app of the address step in hand stands: not asked for yet, asked for, or resolved to a bundle id.
    private var appResolution = AppResolution.notAsked
    /// True once the command of the unit in hand has been issued, until the unit completes.
    private var issued = false
    /// The pieces typed so far and the steps finished so far, which give the progress.
    private var completedPieces = 0
    private var completedSteps = 0

    /// The run plan of `action`, or nil when the action is not a macro or the rules refuse its steps or its text.
    /// The pause between two pieces is `pacingMilliseconds`. `ownBundleID` is Touchbara's own bundle id: an address
    /// step whose app has that id stops the run, and so does every address step while the id is nil, since such a
    /// step cannot be shown to open another app. The id has no default, so a caller states the id it knows.
    public init?(
        action: BarAction,
        pacingMilliseconds: Int = MacroRunPlan.defaultPacingMilliseconds,
        ownBundleID: String?
    ) {
        guard let steps = Self.runnableSteps(of: action) else { return nil }
        let units = Self.makeUnits(for: steps, pacing: pacingMilliseconds)
        guard !units.isEmpty else { return nil }
        self.steps = steps
        self.pieces = steps.flatMap(Self.typedPieces(of:))
        self.pacingMilliseconds = pacingMilliseconds
        self.ownBundleID = ownBundleID
        self.units = units
        self.countsPieces = Self.isTypeText(action)
    }

    /// How far the run has got, from 0 to 1. A Type Text run counts typed pieces over pieces, and a Run Steps run
    /// counts finished steps over steps. A finished run shows 1, and a stopped run keeps the share it had.
    public var progress: Double {
        if state == .finished { return 1 }
        let done = countsPieces ? completedPieces : completedSteps
        let total = countsPieces ? pieces.count : steps.count
        return Double(done) / Double(max(total, 1))
    }

    /// Takes one event the runner reported, and returns the commands it answers with, in order. An event that the
    /// run does not expect returns no command and changes nothing.
    public mutating func handle(_ event: MacroRunEvent) -> [MacroRunCommand] {
        switch state {
        case .ready:
            return start(with: event)
        case .running:
            return running(event)
        case .waitingForApp(let bundleID):
            return waiting(for: bundleID, event)
        case .finished, .stopped:
            return []
        }
    }

    // MARK: Building the run

    /// The steps the action runs, or nil when the action is not a macro or its rules refuse it.
    private static func runnableSteps(of action: BarAction) -> [MacroStep]? {
        switch action {
        case .typeText(let text, let pressReturn):
            guard BarAction.typeTextProblem(text) == nil else { return nil }
            return pressReturn ? [.typeText(text), returnKeyStep] : [.typeText(text)]
        case .steps(let steps):
            return MacroRule.stepsProblem(steps) == nil ? steps : nil
        case .keystroke, .mediaKey, .openURL, .switchGroup, .runScript, .appCommand:
            return nil
        }
    }

    /// True for a Type Text action.
    private static func isTypeText(_ action: BarAction) -> Bool {
        if case .typeText = action { return true }
        return false
    }

    /// The typed pieces of one step: the cut of its text, or none for a step that types nothing.
    private static func typedPieces(of step: MacroStep) -> [[UInt16]] {
        guard case .typeText(let text) = step else { return [] }
        return TypedPieces.cut(text)
    }

    /// The units of `steps` in order. A keystroke is one unit, an address step is one unit that waits for its app,
    /// a Wait step is one pause, and each typed piece is one unit. A pause sits between two pieces that come one
    /// after the other.
    private static func makeUnits(for steps: [MacroStep], pacing: Int) -> [MacroRunUnit] {
        var units: [MacroRunUnit] = []
        var nextPiece = 0
        for (stepIndex, step) in steps.enumerated() {
            switch step {
            case .keystroke:
                units.append(.key(step: stepIndex))
            case .openURL:
                units.append(.open(step: stepIndex))
            case .typeText(let text):
                let count = TypedPieces.cut(text).count
                nextPiece = appendPieces(count: count, from: nextPiece, pacing: pacing, to: &units)
            case .wait(let milliseconds):
                units.append(.wait(milliseconds: milliseconds))
            }
        }
        return units
    }

    /// Appends `count` piece units numbered from `firstIndex`, with a pause before each piece that follows another
    /// piece. Returns the number of the next piece.
    private static func appendPieces(
        count: Int, from firstIndex: Int, pacing: Int, to units: inout [MacroRunUnit]
    ) -> Int {
        for offset in 0..<count {
            if units.last?.isPiece == true {
                units.append(.gap(milliseconds: pacing))
            }
            units.append(.piece(index: firstIndex + offset, endsStep: offset == count - 1))
        }
        return firstIndex + count
    }

    // MARK: Each state

    /// The start check. A refusal stops the run. A pass remembers the process, and the start check is the front
    /// check of the first unit.
    private mutating func start(with event: MacroRunEvent) -> [MacroRunCommand] {
        guard case .started(let allowed, let processID) = event else { return [] }
        guard allowed else { return stop(.refusedAtStart) }
        frontProcessID = processID
        frontChecked = true
        state = .running
        return issueIfReady()
    }

    /// The events of a run in progress: the checks of the unit in hand, its completion, and the stops.
    private mutating func running(_ event: MacroRunEvent) -> [MacroRunCommand] {
        switch event {
        case .frontProcess(let processID, _):
            return checkFront(processID)
        case .secureCheck(let refused):
            return checkSecure(refused: refused)
        case .appResolved(let step, let bundleID):
            return resolveApp(step: step, bundleID: bundleID)
        case .stepDone, .pieceTyped, .paceElapsed:
            return complete(with: event)
        case .appWaitTimedOut(let step):
            return expireAppWait(step: step)
        case .pressedAgain:
            return stop(.pressedAgain)
        case .started:
            return []
        }
    }

    /// The events of a run waiting for its address step's app. Only the bundle id of that app ends the wait. A
    /// timeout of that step or a second press stops the run, and every other event changes nothing.
    private mutating func waiting(for bundleID: String, _ event: MacroRunEvent) -> [MacroRunCommand] {
        switch event {
        case .frontProcess(let processID, let frontBundleID):
            return frontBundleID == bundleID ? openedAppInFront(processID) : []
        case .appWaitTimedOut(let step):
            return expireAppWait(step: step)
        case .pressedAgain:
            return stop(.pressedAgain)
        case .started, .secureCheck, .pieceTyped, .stepDone, .paceElapsed, .appResolved:
            return []
        }
    }

    // MARK: The checks and the completions

    /// A front check. A process other than the one the run is checked against stops the run. The same process
    /// passes the check for the unit in hand, and the unit is issued once all its checks have passed.
    private mutating func checkFront(_ processID: Int32) -> [MacroRunCommand] {
        guard processID == frontProcessID else { return stop(.anotherAppInFront) }
        frontChecked = true
        return issueIfReady()
    }

    /// A secure check, which applies to a typed piece only. A refusal stops the run, and a pass is recorded.
    private mutating func checkSecure(refused: Bool) -> [MacroRunCommand] {
        guard currentUnit.isPiece else { return [] }
        guard !refused else { return stop(.secureInputOrPasswordField) }
        secureChecked = true
        return issueIfReady()
    }

    /// The runner answered for the address step at `step`. Only the step in hand takes the answer, so an answer for
    /// another step changes nothing. Touchbara stops the run before the step runs, and so does every app while
    /// Touchbara's own bundle id is not known. Any other app is kept, and the step is issued once its front check has
    /// passed as well.
    private mutating func resolveApp(step: Int, bundleID: String) -> [MacroRunCommand] {
        guard currentUnit.addressStep == step else { return [] }
        guard !isTouchbara(bundleID) else { return stop(.anotherAppInFront) }
        appResolution = .resolved(bundleID: bundleID)
        return issueIfReady()
    }

    /// The wait of the address step at `step` ran out, or the runner could not resolve its app. Only the step in hand
    /// stops the run: a timeout for another step is a late report, and it changes nothing.
    private mutating func expireAppWait(step: Int) -> [MacroRunCommand] {
        guard currentUnit.addressStep == step else { return [] }
        return stop(.appDidNotOpen)
    }

    /// A completion ends the unit in hand, but only when its command was issued and the event is the one for its kind.
    private mutating func complete(with event: MacroRunEvent) -> [MacroRunCommand] {
        guard issued, currentUnit.completes(with: event) else { return [] }
        return completeUnit(readFront: false)
    }

    /// The app of an address step is in front. The wait ends, and this process is the one the checks compare with
    /// from now on. The front read that found it is also the front check of the next unit.
    private mutating func openedAppInFront(_ processID: Int32) -> [MacroRunCommand] {
        frontProcessID = processID
        state = .running
        return completeUnit(readFront: true)
    }

    // MARK: Moving on

    /// The unit in hand is done, and the run moves on. The run finishes after the last unit. Otherwise the next unit
    /// waits for its own checks, which only a front read that came with this completion has already passed.
    private mutating func completeUnit(readFront: Bool) -> [MacroRunCommand] {
        countCompletion()
        position += 1
        issued = false
        frontChecked = readFront
        secureChecked = false
        appResolution = .notAsked
        guard position < units.count else {
            state = .finished
            return [.finish]
        }
        return issueIfReady()
    }

    /// Issues the command of the unit in hand, once its checks have passed and it has not been issued yet. A typed
    /// piece needs its secure check as well as the front check. An address step needs its app as well, and its
    /// command goes out together with the wait for that app.
    private mutating func issueIfReady() -> [MacroRunCommand] {
        guard state == .running, !issued, frontChecked else { return [] }
        if let step = currentUnit.addressStep {
            return issueAddressStep(step)
        }
        guard secureChecked || !currentUnit.isPiece else { return [] }
        issued = true
        return [command(for: currentUnit)]
    }

    /// Asks the runner for the app of the address step at `step`, once. When the answer is a known app, the step goes
    /// out together with its wait for that app. Until then the run waits.
    private mutating func issueAddressStep(_ step: Int) -> [MacroRunCommand] {
        switch appResolution {
        case .notAsked:
            appResolution = .asked
            return [.resolveApp(step: step)]
        case .asked:
            return []
        case .resolved(let bundleID):
            issued = true
            state = .waitingForApp(bundleID: bundleID)
            return [command(for: currentUnit), .waitForApp(bundleID: bundleID, seconds: Self.appWaitSeconds)]
        }
    }

    /// Counts the unit in hand as done for the progress. A piece counts as a piece, and as a step when it ends its
    /// text. A key, an address and a Wait step count as steps.
    private mutating func countCompletion() {
        switch currentUnit {
        case .piece(_, let endsStep):
            completedPieces += 1
            if endsStep { completedSteps += 1 }
        case .key, .open, .wait:
            completedSteps += 1
        case .gap:
            break
        }
    }

    /// Stops the run for `reason`. Nothing more is typed or pressed.
    private mutating func stop(_ reason: MacroStopReason) -> [MacroRunCommand] {
        state = .stopped(reason)
        return [.stop(reason)]
    }

    /// True for Touchbara's own bundle id. While that id is not known, every bundle id counts as Touchbara's, so an
    /// address step never opens an app that it cannot tell apart from Touchbara.
    private func isTouchbara(_ bundleID: String) -> Bool {
        guard let ownBundleID else { return true }
        return bundleID == ownBundleID
    }

    /// The unit that the run is on.
    private var currentUnit: MacroRunUnit {
        units[position]
    }

    /// The command that carries out `unit`.
    private func command(for unit: MacroRunUnit) -> MacroRunCommand {
        switch unit {
        case .key(let step), .open(let step):
            return .runStep(index: step)
        case .piece(let index, _):
            return .typePiece(index: index)
        case .gap(let milliseconds), .wait(let milliseconds):
            return .pace(milliseconds: milliseconds)
        }
    }
}

/// Where the app of an address step stands. The runner is asked once for each unit, and its answer is kept until
/// the unit completes.
private enum AppResolution: Equatable, Sendable {
    /// The runner has not been asked yet.
    case notAsked
    /// The runner has been asked, and its answer is still to come.
    case asked
    /// The answer: a bundle id that is not Touchbara's.
    case resolved(bundleID: String)
}

/// One unit of a run, with the command it is issued as and the event that completes it.
private enum MacroRunUnit: Equatable, Sendable {
    /// A keystroke step, issued as `runStep`, which completes on `stepDone`.
    case key(step: Int)
    /// An address step, issued as `runStep` together with the wait for the app that handles the address. No event
    /// completes it on its own: its app's front process ends the wait.
    case open(step: Int)
    /// A typed piece, issued as `typePiece` with its index across the run, which completes on `pieceTyped`.
    /// `endsStep` is true for the last piece of its text.
    case piece(index: Int, endsStep: Bool)
    /// A pause between two pieces, issued as `pace`, which completes on `paceElapsed`.
    case gap(milliseconds: Int)
    /// A Wait step, issued as `pace`, which completes on `paceElapsed`.
    case wait(milliseconds: Int)

    /// True for a typed piece.
    var isPiece: Bool {
        if case .piece = self { return true }
        return false
    }

    /// The step of an address step, which waits for the app that handles its address, or nil for any other unit.
    var addressStep: Int? {
        if case .open(let step) = self { return step }
        return nil
    }

    /// True when `event` completes this unit: a step done for a keystroke, a piece typed, or a pause passed.
    /// An address step has no such event, so no event completes it.
    func completes(with event: MacroRunEvent) -> Bool {
        switch (self, event) {
        case (.key, .stepDone), (.piece, .pieceTyped), (.gap, .paceElapsed), (.wait, .paceElapsed):
            return true
        default:
            return false
        }
    }
}
