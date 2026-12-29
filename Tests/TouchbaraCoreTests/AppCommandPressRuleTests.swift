import Testing

@testable import TouchbaraCore

/// The press decision of an app command button. A press runs its route only when the route exists, the key the user
/// mapped is a command of the table, Herdr is installed with its tool, Herdr is running, and the button is not busy.
/// A refusal names the first condition that fails, in the order `AppCommandPressRule` checks them.
@Suite("App command press decision")
struct AppCommandPressRuleTests {
    /// The route to Split Down, offered in the test table.
    private static func splitDownRoute() throws -> AppCommandRoute {
        try #require(
            AppCommandRoute.of(
                .appCommand(button: "app.herdr.split-down"), in: AppCommandFixtures.offeredHerdrRows))
    }

    /// Input: the route to Split Down, the key answer `.command("pane.split:down")` (the shipped key mapped to the
    /// same command), and Herdr installed with its tool present, running and not busy. Expected: `.run` with that
    /// route. Why: when every condition holds, the press runs the route.
    @Test("a press runs the route when every condition holds")
    func everyConditionRunsTheRoute() throws {
        let route = try Self.splitDownRoute()
        let decision = AppCommandPressRule.decide(
            route: route, key: .command("pane.split:down"), installation: .installed, running: true,
            busy: false)
        #expect(decision == .run(route))
    }

    /// Input: the key answer `.shippedDefault` (the file has no entry for the key), with every other condition holding.
    /// Expected: `.run` with the route. Why: Herdr's shipped command for the key is the table's own, so a missing entry
    /// must not stop the button.
    @Test("a shipped default key runs the route")
    func shippedDefaultKeyRuns() throws {
        let route = try Self.splitDownRoute()
        let decision = AppCommandPressRule.decide(
            route: route, key: .shippedDefault, installation: .installed, running: true, busy: false)
        #expect(decision == .run(route))
    }

    /// Input: no route, with every other condition holding. Expected: refused as `noRoute`. Why: a reference to a row
    /// the table does not offer has no route, so nothing can run whatever the app's state.
    @Test("no route refuses as noRoute")
    func noRouteRefuses() {
        let decision = AppCommandPressRule.decide(
            route: nil, key: .shippedDefault, installation: .installed, running: true, busy: false)
        #expect(decision == .refused(.noRoute))
    }

    /// Input: the key answer `.notACommand` (the user mapped the key to text or to a terminal), with every other
    /// condition holding. Expected: refused as `keyNotACommand`. Why: Touchbara runs only the table's commands, so
    /// a key that holds anything else keeps the button from running.
    @Test("a key that is not a command refuses as keyNotACommand")
    func keyNotACommandRefuses() throws {
        let route = try Self.splitDownRoute()
        let decision = AppCommandPressRule.decide(
            route: route, key: .notACommand, installation: .installed, running: true, busy: false)
        #expect(decision == .refused(.keyNotACommand))
    }

    /// Input: the key answer `.outsideSet("pane.split:left")`, a command the table does not hold, with every other
    /// condition holding. Expected: refused as `keyNotACommand`. Why: a command outside the table is never run, and the
    /// button reads the same as a key that is not a command.
    @Test("a command outside the table refuses as keyNotACommand")
    func commandOutsideTheTableRefuses() throws {
        let route = try Self.splitDownRoute()
        let decision = AppCommandPressRule.decide(
            route: route, key: .outsideSet("pane.split:left"), installation: .installed, running: true,
            busy: false)
        #expect(decision == .refused(.keyNotACommand))
    }

    /// Input: Herdr not installed, with every other condition holding. Expected: refused as `notInstalled`. Why:
    /// with no app there is nothing to run the command, and the button says the app is not on this Mac.
    @Test("an app that is not installed refuses as notInstalled")
    func notInstalledRefuses() throws {
        let route = try Self.splitDownRoute()
        let decision = AppCommandPressRule.decide(
            route: route, key: .shippedDefault, installation: .notInstalled, running: true, busy: false)
        #expect(decision == .refused(.notInstalled))
    }

    /// Input: Herdr installed with its command tool missing, with every other condition holding. Expected: refused as
    /// `toolMissing`. Why: an installed Herdr whose tool is gone needs its own sentence, since "not running" would lie
    /// about the state.
    @Test("an installed app whose tool is missing refuses as toolMissing")
    func toolMissingRefuses() throws {
        let route = try Self.splitDownRoute()
        let decision = AppCommandPressRule.decide(
            route: route, key: .shippedDefault, installation: .toolMissing, running: true, busy: false)
        #expect(decision == .refused(.toolMissing))
    }

    /// Input: Herdr installed with its tool, not running, with every other condition holding. Expected: refused as
    /// `notRunning`. Why: the tool reaches Herdr only through a running app, so a press waits for the user to start it.
    @Test("an app that is not running refuses as notRunning")
    func notRunningRefuses() throws {
        let route = try Self.splitDownRoute()
        let decision = AppCommandPressRule.decide(
            route: route, key: .shippedDefault, installation: .installed, running: false, busy: false)
        #expect(decision == .refused(.notRunning))
    }

    /// Input: every other condition holding, and the button busy with a run already going. Expected: refused as
    /// `busy`. Why: a second press while a run is going is ignored, so a button never starts two runs at once.
    @Test("a press while the button is busy refuses as busy")
    func busyRefuses() throws {
        let route = try Self.splitDownRoute()
        let decision = AppCommandPressRule.decide(
            route: route, key: .shippedDefault, installation: .installed, running: true, busy: true)
        #expect(decision == .refused(.busy))
    }

    /// Input: a press where every condition fails at once, then each failure removed in turn: no route, the key not
    /// a command, Herdr not installed, its tool missing, Herdr not running, and the button busy. Expected: the refusal
    /// names noRoute first, then keyNotACommand, notInstalled, toolMissing, notRunning and busy, and the press runs
    /// once nothing fails. Why: the words a dimmed button shows come from one reason, so the order of the checks is
    /// fixed.
    @Test("when several conditions fail, the first in order names the refusal")
    func firstFailingConditionNamesTheRefusal() throws {
        let route = try Self.splitDownRoute()
        let allFail = AppCommandPressRule.decide(
            route: nil, key: .notACommand, installation: .notInstalled, running: false, busy: true)
        #expect(allFail == .refused(.noRoute))
        let routeFound = AppCommandPressRule.decide(
            route: route, key: .notACommand, installation: .notInstalled, running: false, busy: true)
        #expect(routeFound == .refused(.keyNotACommand))
        let keyFound = AppCommandPressRule.decide(
            route: route, key: .shippedDefault, installation: .notInstalled, running: false, busy: true)
        #expect(keyFound == .refused(.notInstalled))
        let toolGone = AppCommandPressRule.decide(
            route: route, key: .shippedDefault, installation: .toolMissing, running: false, busy: true)
        #expect(toolGone == .refused(.toolMissing))
        let notRunning = AppCommandPressRule.decide(
            route: route, key: .shippedDefault, installation: .installed, running: false, busy: true)
        #expect(notRunning == .refused(.notRunning))
        let busy = AppCommandPressRule.decide(
            route: route, key: .shippedDefault, installation: .installed, running: true, busy: true)
        #expect(busy == .refused(.busy))
        let idle = AppCommandPressRule.decide(
            route: route, key: .shippedDefault, installation: .installed, running: true, busy: false)
        #expect(idle == .run(route))
    }

    /// Input: each of the four key answers. Expected: a command and the shipped default offer the button, and an answer
    /// outside the table and a key that is not a command do not. Why: the same rule decides whether a placed button is
    /// dimmed and whether it is offered in Settings and on the Edit Bar.
    @Test("a key answer offers the button only when it is a command or the shipped default")
    func keyAnswerOffersOnlyACommand() {
        #expect(HerdrKeyAnswer.command("pane.split:down").offersButton)
        #expect(HerdrKeyAnswer.shippedDefault.offersButton)
        #expect(!HerdrKeyAnswer.outsideSet("pane.split:left").offersButton)
        #expect(!HerdrKeyAnswer.notACommand.offersButton)
    }
}
