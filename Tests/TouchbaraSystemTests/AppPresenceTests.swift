import Testing

@testable import TouchbaraSystem

/// The installed and running state of one app, read through a source. The tests answer with a fake source,
/// so no test asks the workspace what is installed or running.
@Suite("App presence")
struct AppPresenceTests {
    /// Input: a source where the app is installed and also running. Expected: the status says installed and
    /// running. Why: the press decision reads both answers for the same app.
    @Test("an installed app that is running reports both")
    func installedAndRunningReportsBoth() {
        let source = FakeAppPresenceSource(installed: ["dev.herdr.app"], running: ["dev.herdr.app"])
        let status = AppPresence(source: source).status(bundleID: "dev.herdr.app")
        #expect(status == AppPresenceStatus(installed: true, running: true))
    }

    /// Input: a source where the app is installed but not running. Expected: installed, not running. Why: a
    /// button for an app that is not running is dimmed for that reason, which differs from an app that is not
    /// on this Mac.
    @Test("an installed app that is not running reports installed only")
    func installedButNotRunningReportsInstalledOnly() {
        let source = FakeAppPresenceSource(installed: ["dev.herdr.app"], running: [])
        let status = AppPresence(source: source).status(bundleID: "dev.herdr.app")
        #expect(status == AppPresenceStatus(installed: true, running: false))
    }

    /// Input: a source that knows no app. Expected: neither installed nor running. Why: an app that is not on
    /// this Mac is not running either, and both answers say so.
    @Test("an app the source does not know reports neither")
    func unknownAppReportsNeither() {
        let source = FakeAppPresenceSource(installed: [], running: [])
        let status = AppPresence(source: source).status(bundleID: "dev.herdr.app")
        #expect(status == AppPresenceStatus(installed: false, running: false))
    }

    /// Input: a source that reports an app as running but not installed. Expected: the status reports exactly
    /// that. Why: the status is the source's answer as given, and the press decision decides what the
    /// combination means.
    @Test("the status reports the source's two answers as they are")
    func statusReportsTheSourceAnswers() {
        let source = FakeAppPresenceSource(installed: [], running: ["dev.herdr.app"])
        let status = AppPresence(source: source).status(bundleID: "dev.herdr.app")
        #expect(status == AppPresenceStatus(installed: false, running: true))
    }

    /// Input: a source that knows "dev.herdr.app", asked for the same id with different capitals. Expected:
    /// neither answer is yes. Why: bundle ids match exactly, so a different spelling names a different app.
    @Test("a bundle id matches only exactly")
    func bundleIDMatchesOnlyExactly() {
        let source = FakeAppPresenceSource(installed: ["dev.herdr.app"], running: ["dev.herdr.app"])
        let status = AppPresence(source: source).status(bundleID: "Dev.Herdr.App")
        #expect(status == AppPresenceStatus(installed: false, running: false))
    }
}

/// Answers the two questions from fixed sets of bundle ids.
private struct FakeAppPresenceSource: AppPresenceSource {
    let installed: Set<String>
    let running: Set<String>

    func isInstalled(bundleID: String) -> Bool {
        installed.contains(bundleID)
    }

    func isRunning(bundleID: String) -> Bool {
        running.contains(bundleID)
    }
}
