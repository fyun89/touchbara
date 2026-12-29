import Testing

@testable import TouchbaraCore

@Suite("What an app's state reads as for an app command button")
struct AppCommandReadingTests {
    @Test("an app that is not on this Mac is not installed, whatever its tool says")
    func notOnThisMacIsNotInstalled() {
        // Input: the app is not on this Mac, and a tool is found at its path.
        // Expected: the app reads as not installed, and it is not running.
        // Why: a stray tool file must not make a missing app look installed.
        let reading = AppCommandReading.reading(appInstalled: false, running: false, toolFound: true)
        #expect(reading == AppCommandReading(installation: .notInstalled, running: false))
    }

    @Test("an installed app whose tool is at its path reads as installed")
    func installedWithToolIsInstalled() {
        // Input: the app is on this Mac, its tool is at its path, and the app runs.
        // Expected: installed and running.
        // Why: this is the one state in which a press may run.
        let reading = AppCommandReading.reading(appInstalled: true, running: true, toolFound: true)
        #expect(reading == AppCommandReading(installation: .installed, running: true))
    }

    @Test("an installed app whose tool is missing reads as tool missing")
    func installedWithoutToolIsToolMissing() {
        // Input: the app is on this Mac, its tool is not at its path, and the app is stopped.
        // Expected: tool missing, and stopped.
        // Why: the bar shows the tool-missing words, not the not-installed words.
        let reading = AppCommandReading.reading(appInstalled: true, running: false, toolFound: false)
        #expect(reading == AppCommandReading(installation: .toolMissing, running: false))
    }

    @Test("the missing reading says the app is not on this Mac and is not running")
    func missingReadingIsNotOnThisMac() {
        // Input: the reading before any read, and the reading of a button with no row.
        // Expected: not installed and not running.
        // Why: nothing is known yet, so nothing may run and no app is claimed to be present.
        #expect(AppCommandReading.missing == AppCommandReading(installation: .notInstalled, running: false))
    }
}
