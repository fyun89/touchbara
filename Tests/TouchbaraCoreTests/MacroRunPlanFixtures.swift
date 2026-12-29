import Foundation
import Testing

@testable import TouchbaraCore

/// The shared fixtures of the run plan tests: the ids, the texts, the steps and the events. The ids are made
/// up: `startedApp` is the app a run started in, `otherApp` is any other app, `openedApp` is the app that an
/// Open App step brings forward, `browserApp` is the browser that a web address opens in, and `touchbaraApp` is
/// Touchbara itself.
enum MacroRunFixture {
    static let startedApp: Int32 = 100
    static let otherApp: Int32 = 200
    static let openedApp: Int32 = 300
    static let touchbaraApp: Int32 = 999
    static let browserApp: Int32 = 400
    static let openedBundle = "com.example.opened"
    static let otherBundle = "com.example.other"
    static let browserBundle = "com.example.browser"
    /// Touchbara's own bundle id, which the plans of the tests are told about.
    static let touchbaraBundle = "com.example.touchbara"
    /// The pause between two pieces that the tests give a plan. It is a value of its own, so a test that
    /// reads a pause can tell it from the default.
    static let pacing = 40
    static let appURL = URL(fileURLWithPath: "/Applications/Example.app")
    static let webURL = URL(string: "https://example.com/")!
    /// One piece of two units.
    static let shortText = "ab"
    /// Three pieces: 20, 20 and 5 units.
    static let longText = String(repeating: "a", count: 45)
    static let keyStep = MacroStep.keystroke(keyCode: 1, modifiers: [])
    static let keys = BarAction.steps([keyStep])
    static let typed = BarAction.typeText(shortText, pressReturn: false)
    static let typedLong = BarAction.typeText(longText, pressReturn: false)
    static let appThenKey = BarAction.steps([.openURL(appURL), keyStep])
    static let keyThenApp = BarAction.steps([keyStep, .openURL(appURL)])
    static let webThenKey = BarAction.steps([.openURL(webURL), keyStep])

    static let started = MacroRunEvent.started(allowed: true, processID: startedApp)
    static let refusedStart = MacroRunEvent.started(allowed: false, processID: startedApp)
    static let sameFront = MacroRunEvent.frontProcess(processID: startedApp, bundleID: nil)
    static let otherFront = MacroRunEvent.frontProcess(processID: otherApp, bundleID: otherBundle)
    static let openedFront = MacroRunEvent.frontProcess(processID: openedApp, bundleID: openedBundle)
    static let browserFront = MacroRunEvent.frontProcess(processID: browserApp, bundleID: browserBundle)
    static let secureClear = MacroRunEvent.secureCheck(refused: false)
    static let secureRefused = MacroRunEvent.secureCheck(refused: true)

    /// The plan of `action` with the fixture pacing and Touchbara's own bundle id. The rule must accept the action,
    /// or the test that asks fails.
    static func makePlan(_ action: BarAction, ownBundleID: String? = touchbaraBundle) throws -> MacroRunPlan {
        try #require(MacroRunPlan(action: action, pacingMilliseconds: pacing, ownBundleID: ownBundleID))
    }

    /// The bundle id of the app that handles the address step, or nil when the step is not an address. An app
    /// bundle is handled by itself, and a web address by the browser.
    static func handler(of step: MacroStep) -> String? {
        guard case .openURL(let url) = step else { return nil }
        return MacroRule.opensAnApp(url) ? openedBundle : browserBundle
    }

    /// The process that has `bundleID` in front: the browser for the browser's bundle id, and the opened app for
    /// any other bundle id.
    static func processID(for bundleID: String) -> Int32 {
        bundleID == browserBundle ? browserApp : openedApp
    }

    /// Sends `events` to `plan` in order and returns every command the plan answered, in order.
    static func drive(_ plan: inout MacroRunPlan, _ events: [MacroRunEvent]) -> [MacroRunCommand] {
        events.flatMap { plan.handle($0) }
    }

    /// The most events a healthy run may take before the test calls it stuck. A correct run takes far fewer.
    private static let playBudget = 1_000

    /// Plays the run of `action` the way a healthy runner does, and returns every command the plan issued, in
    /// order. The runner reports its checks whenever the plan is waiting for them, and it reports the
    /// completion of each command it carries out.
    static func play(_ action: BarAction) throws -> [MacroRunCommand] {
        var plan = try makePlan(action)
        var runner = HealthyRunner(steps: plan.steps)
        var pending = plan.handle(started)
        var issued: [MacroRunCommand] = []
        var budget = playBudget
        while (plan.state == .running || !pending.isEmpty) && budget > 0 {
            budget -= 1
            if pending.isEmpty {
                pending = runner.checks.flatMap { plan.handle($0) }
                continue
            }
            let command = pending.removeFirst()
            issued.append(command)
            for event in runner.completion(of: command) {
                pending.append(contentsOf: plan.handle(event))
            }
        }
        return issued
    }
}

/// The events a healthy runner reports: every check passes, and each command reports its completion. The runner
/// answers an app request with the app that handles the address, and once an address step's wait ends, the front
/// process is that app.
struct HealthyRunner {
    let steps: [MacroStep]
    var front: Int32 = MacroRunFixture.startedApp

    /// The checks a healthy runner reports before the next unit: the front process as it is now, and the secure
    /// state. A check that is not needed for the next unit is ignored by the plan.
    var checks: [MacroRunEvent] {
        [.frontProcess(processID: front, bundleID: nil), .secureCheck(refused: false)]
    }

    /// The events that complete `command`, in the order a healthy runner reports them. A keystroke is done once it
    /// has run. An address step has no completion of its own: the front process of its app ends the wait that it
    /// was issued with.
    mutating func completion(of command: MacroRunCommand) -> [MacroRunEvent] {
        switch command {
        case .resolveApp(let step):
            guard let handler = MacroRunFixture.handler(of: steps[step]) else { return [] }
            return [.appResolved(step: step, bundleID: handler)]
        case .runStep(let index):
            if case .openURL = steps[index] {
                return []
            }
            return [.stepDone]
        case .typePiece:
            return [.pieceTyped]
        case .pace:
            return [.paceElapsed]
        case .waitForApp(let bundleID, _):
            front = MacroRunFixture.processID(for: bundleID)
            return [.frontProcess(processID: front, bundleID: bundleID)]
        case .finish, .stop:
            return []
        }
    }
}
