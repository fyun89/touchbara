import Testing

@testable import TouchbaraCore

private typealias Fixture = MacroRunFixture

/// The interaction matrix of the run plan: every event the runner can report, in every state the plan can be in.
/// Each state is a run after the events that lead to it, and the table gives the answer that each event gets in it.
@Suite("Macro run plan: interaction matrix")
struct MacroRunPlanMatrixTests {
    /// The states of the matrix, in the order the table lists them. An Open App step asks for its app first, and then
    /// issues its command and its wait together once the app is known. A state that is waiting for a check has not
    /// issued its command yet, and an issued state is carrying its command out.
    private enum Scenario: CaseIterable {
        case ready
        case keyIssued
        case openAwaitingChecks
        case openAwaitingFront
        case openAwaitingResolve
        case appWaiting
        case webWaiting
        case pieceAwaitingSecure
        case pieceIssued
        case gapAwaitingFront
        case gapIssued
        case pieceAwaitingChecks
        case waitIssued
        case keyAfterApp
        case finished
        case stoppedAtStart
        case stoppedAnotherApp
        case stoppedSecure
        case stoppedAppDidNotOpen
        case stoppedPressedAgain
    }

    /// What the plan must answer to one event in one state.
    private enum Answer: Equatable {
        /// No command, and the plan is exactly as it was.
        case nothing
        /// No command, and the plan changed while it is still running: a check passed, an answer was kept, or a pause
        /// ended and the next unit waits for its checks.
        case recorded
        /// These commands, and the state after them.
        case issues([MacroRunCommand], MacroRunState)

        /// A stop for `reason`, which ends the run.
        static func halts(_ reason: MacroStopReason) -> Answer {
            .issues([.stop(reason)], .stopped(reason))
        }
    }

    /// How a state is reached: the action of its plan, the events that lead the plan to the state, and the step that
    /// the run is on there. The events about an address step name that step, or the step beside it.
    private struct Recipe {
        let action: BarAction
        let leadIn: [MacroRunEvent]
        let stepInHand: Int
    }

    private static let start = Fixture.started
    private static let front = Fixture.sameFront
    private static let secure = Fixture.secureClear
    private static let wait = BarAction.steps([.wait(milliseconds: 300)])
    /// The answer for the first step, which opens the app the Open App step names.
    private static let appOpened = MacroRunEvent.appResolved(step: 0, bundleID: Fixture.openedBundle)
    /// The number of events in the matrix, and so the number of answers in each row.
    private static let eventCount = 16

    /// The answer that issues the open of the address step at `step` together with its wait for `bundleID`.
    private static func opens(step: Int, waitingFor bundleID: String) -> Answer {
        .issues(
            [.runStep(index: step), .waitForApp(bundleID: bundleID, seconds: 5)],
            .waitingForApp(bundleID: bundleID))
    }

    /// The events of the matrix, each with a label, for a run whose step in hand is `step`. The table's rows answer
    /// them in this order. An event about another step names the step beside the one in hand.
    private static func matrixEvents(stepInHand step: Int) -> [(label: String, event: MacroRunEvent)] {
        let elsewhere = step == 0 ? 1 : 0
        return [
            ("the start check passes", Fixture.started),
            ("the start check refuses", Fixture.refusedStart),
            ("the front is the app the run started in", Fixture.sameFront),
            ("the front is another app", Fixture.otherFront),
            ("the front is the app an Open App step opened", Fixture.openedFront),
            ("the secure check passes", Fixture.secureClear),
            ("the secure check refuses", Fixture.secureRefused),
            ("a piece is typed", .pieceTyped),
            ("a step is done", .stepDone),
            (
                "an app is resolved for the step in hand",
                .appResolved(step: step, bundleID: Fixture.openedBundle)
            ),
            (
                "the app for the step in hand is Touchbara",
                .appResolved(step: step, bundleID: Fixture.touchbaraBundle)
            ),
            (
                "an app is resolved for another step",
                .appResolved(step: elsewhere, bundleID: Fixture.openedBundle)
            ),
            ("a pause has passed", .paceElapsed),
            ("the wait of the step in hand times out", .appWaitTimedOut(step: step)),
            ("the wait of another step times out", .appWaitTimedOut(step: elsewhere)),
            ("the button is pressed again", .pressedAgain)
        ]
    }

    /// The action and the events that lead a plan to each scenario. A web address waits for its app the way an app
    /// step does, so its row has the same answers as the app row.
    private static let recipes: [Scenario: Recipe] = [
        .ready: Recipe(action: Fixture.keys, leadIn: [], stepInHand: 0),
        .keyIssued: Recipe(action: Fixture.keys, leadIn: [start], stepInHand: 0),
        .openAwaitingChecks: Recipe(action: Fixture.keyThenApp, leadIn: [start, .stepDone], stepInHand: 1),
        .openAwaitingFront: Recipe(
            action: Fixture.keyThenApp,
            leadIn: [start, .stepDone, .appResolved(step: 1, bundleID: Fixture.openedBundle)],
            stepInHand: 1),
        .openAwaitingResolve: Recipe(action: Fixture.appThenKey, leadIn: [start], stepInHand: 0),
        .appWaiting: Recipe(action: Fixture.appThenKey, leadIn: [start, appOpened], stepInHand: 0),
        .webWaiting: Recipe(action: Fixture.webThenKey, leadIn: [start, appOpened], stepInHand: 0),
        .pieceAwaitingSecure: Recipe(action: Fixture.typed, leadIn: [start], stepInHand: 0),
        .pieceIssued: Recipe(action: Fixture.typed, leadIn: [start, secure], stepInHand: 0),
        .gapAwaitingFront: Recipe(
            action: Fixture.typedLong, leadIn: [start, secure, .pieceTyped], stepInHand: 0),
        .gapIssued: Recipe(
            action: Fixture.typedLong, leadIn: [start, secure, .pieceTyped, front], stepInHand: 0),
        .pieceAwaitingChecks: Recipe(
            action: Fixture.typedLong, leadIn: [start, secure, .pieceTyped, front, .paceElapsed],
            stepInHand: 0),
        .waitIssued: Recipe(action: wait, leadIn: [start], stepInHand: 0),
        .keyAfterApp: Recipe(
            action: Fixture.appThenKey, leadIn: [start, appOpened, Fixture.openedFront], stepInHand: 1),
        .finished: Recipe(action: Fixture.keys, leadIn: [start, .stepDone], stepInHand: 0),
        .stoppedAtStart: Recipe(action: Fixture.keys, leadIn: [Fixture.refusedStart], stepInHand: 0),
        .stoppedAnotherApp: Recipe(action: Fixture.keys, leadIn: [start, Fixture.otherFront], stepInHand: 0),
        .stoppedSecure: Recipe(action: Fixture.typed, leadIn: [start, Fixture.secureRefused], stepInHand: 0),
        .stoppedAppDidNotOpen: Recipe(
            action: Fixture.appThenKey, leadIn: [start, appOpened, .appWaitTimedOut(step: 0)], stepInHand: 0),
        .stoppedPressedAgain: Recipe(action: Fixture.keys, leadIn: [start, .pressedAgain], stepInHand: 0)
    ]

    /// The plan of `scenario`: the plan of its action, driven by the events that lead to the scenario.
    private static func scenarioPlan(_ scenario: Scenario) throws -> MacroRunPlan {
        let recipe = try #require(recipes[scenario])
        var plan = try Fixture.makePlan(recipe.action)
        _ = Fixture.drive(&plan, recipe.leadIn)
        return plan
    }

    /// The answer of each state to the events of `matrixEvents`, in that order: sixteen answers a row. Each row is
    /// written in three groups: the first five events, the next five, and the last six.
    private static let matrix: [Scenario: [Answer]] = [
        .ready: [
            .issues([.runStep(index: 0)], .running), .halts(.refusedAtStart), .nothing, .nothing, .nothing,
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .nothing, .nothing, .nothing, .nothing, .nothing, .nothing
        ],
        .keyIssued: [
            .nothing, .nothing, .nothing, .halts(.anotherAppInFront), .halts(.anotherAppInFront),
            .nothing, .nothing, .nothing, .issues([.finish], .finished), .nothing,
            .nothing, .nothing, .nothing, .nothing, .nothing, .halts(.pressedAgain)
        ],
        .openAwaitingChecks: [
            .nothing, .nothing, .issues([.resolveApp(step: 1)], .running), .halts(.anotherAppInFront),
            .halts(.anotherAppInFront),
            .nothing, .nothing, .nothing, .nothing, .recorded,
            .halts(.anotherAppInFront), .nothing, .nothing, .halts(.appDidNotOpen), .nothing,
            .halts(.pressedAgain)
        ],
        .openAwaitingFront: [
            .nothing, .nothing, opens(step: 1, waitingFor: Fixture.openedBundle), .halts(.anotherAppInFront),
            .halts(.anotherAppInFront),
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .halts(.anotherAppInFront), .nothing, .nothing, .halts(.appDidNotOpen), .nothing,
            .halts(.pressedAgain)
        ],
        .openAwaitingResolve: [
            .nothing, .nothing, .nothing, .halts(.anotherAppInFront), .halts(.anotherAppInFront),
            .nothing, .nothing, .nothing, .nothing, opens(step: 0, waitingFor: Fixture.openedBundle),
            .halts(.anotherAppInFront), .nothing, .nothing, .halts(.appDidNotOpen), .nothing,
            .halts(.pressedAgain)
        ],
        .appWaiting: [
            .nothing, .nothing, .nothing, .nothing, .issues([.runStep(index: 1)], .running),
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .nothing, .nothing, .nothing, .halts(.appDidNotOpen), .nothing,
            .halts(.pressedAgain)
        ],
        .webWaiting: [
            .nothing, .nothing, .nothing, .nothing, .issues([.runStep(index: 1)], .running),
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .nothing, .nothing, .nothing, .halts(.appDidNotOpen), .nothing,
            .halts(.pressedAgain)
        ],
        .pieceAwaitingSecure: [
            .nothing, .nothing, .nothing, .halts(.anotherAppInFront), .halts(.anotherAppInFront),
            .issues([.typePiece(index: 0)], .running), .halts(.secureInputOrPasswordField), .nothing,
            .nothing, .nothing,
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .halts(.pressedAgain)
        ],
        .pieceIssued: [
            .nothing, .nothing, .nothing, .halts(.anotherAppInFront), .halts(.anotherAppInFront),
            .nothing, .halts(.secureInputOrPasswordField), .issues([.finish], .finished), .nothing, .nothing,
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .halts(.pressedAgain)
        ],
        .gapAwaitingFront: [
            .nothing, .nothing, .issues([.pace(milliseconds: Fixture.pacing)], .running),
            .halts(.anotherAppInFront), .halts(.anotherAppInFront),
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .halts(.pressedAgain)
        ],
        .gapIssued: [
            .nothing, .nothing, .nothing, .halts(.anotherAppInFront), .halts(.anotherAppInFront),
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .nothing, .nothing, .recorded, .nothing, .nothing,
            .halts(.pressedAgain)
        ],
        .pieceAwaitingChecks: [
            .nothing, .nothing, .recorded, .halts(.anotherAppInFront), .halts(.anotherAppInFront),
            .recorded, .halts(.secureInputOrPasswordField), .nothing, .nothing, .nothing,
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .halts(.pressedAgain)
        ],
        .waitIssued: [
            .nothing, .nothing, .nothing, .halts(.anotherAppInFront), .halts(.anotherAppInFront),
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .nothing, .nothing, .issues([.finish], .finished), .nothing, .nothing,
            .halts(.pressedAgain)
        ],
        .keyAfterApp: [
            .nothing, .nothing, .halts(.anotherAppInFront), .halts(.anotherAppInFront), .nothing,
            .nothing, .nothing, .nothing, .issues([.finish], .finished), .nothing,
            .nothing, .nothing, .nothing, .nothing, .nothing,
            .halts(.pressedAgain)
        ],
        .finished: silent,
        .stoppedAtStart: silent,
        .stoppedAnotherApp: silent,
        .stoppedSecure: silent,
        .stoppedAppDidNotOpen: silent,
        .stoppedPressedAgain: silent
    ]

    /// The answers of a state that has stopped or finished: every event is ignored.
    private static let silent = [Answer](repeating: .nothing, count: eventCount)

    /// Checks one answer. `commands` and `after` are what the plan answered and how it stands after the
    /// event, and `before` is the plan the event reached.
    private static func verify(
        _ answer: Answer, _ commands: [MacroRunCommand], _ after: MacroRunPlan, _ before: MacroRunPlan,
        _ note: String
    ) {
        switch answer {
        case .nothing:
            #expect(commands.isEmpty && after == before, "\(note): nothing answered, nothing changed")
        case .recorded:
            #expect(commands.isEmpty && after != before && after.state == .running, "\(note): recorded")
        case .issues(let expected, let state):
            #expect(commands == expected && after.state == state, "\(note): \(expected) then \(state)")
        }
    }

    /// Input: every event of `matrixEvents`, in the step in hand of each state, given to that state. Expected: each
    /// answer is the one the table gives, and an event that the table says changes nothing leaves the plan exactly as
    /// it was. Why: every event is either a fact the plan waits for or a stray that must do nothing, so no state issues
    /// a key or a piece before the checks for it have passed, and no Open App step runs before its app is known and is
    /// not Touchbara.
    @Test("every event in every state gets the answer the interaction matrix gives")
    func interactionMatrix() throws {
        for scenario in Scenario.allCases {
            let recipe = try #require(Self.recipes[scenario])
            let before = try Self.scenarioPlan(scenario)
            let answers = Self.matrix[scenario] ?? []
            let events = Self.matrixEvents(stepInHand: recipe.stepInHand)
            #expect(answers.count == Self.eventCount, "\(scenario) gives one answer for every event")
            guard answers.count == Self.eventCount, events.count == Self.eventCount else { continue }
            for (index, entry) in events.enumerated() {
                var after = before
                let commands = after.handle(entry.event)
                Self.verify(answers[index], commands, after, before, "\(scenario) gets \(entry.label)")
            }
        }
    }
}
