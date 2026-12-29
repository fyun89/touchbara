import Foundation
import Testing

@testable import TouchbaraCore

/// The words app buttons show: the detail and tooltip, the accessible name, the dimmed-state tooltips and the command
/// name of the failure line. Each sentence is held in one place, so every surface says the same thing.
@Suite("App button words")
struct AppCommandWordsTests {
    /// Input: the help "Split side by side" of Herdr's split button, and the app "Herdr". Expected: the detail reads
    /// "Split side by side in Herdr". Why: the tooltip and the Settings detail both show what the button does and in
    /// which app, so one sentence serves both.
    @Test("the detail names the help and the app")
    func detailReadsHelpInApp() {
        let detail = AppCommandWords.detail(help: "Split side by side", app: "Herdr")
        #expect(detail == "Split side by side in Herdr")
    }

    /// Input: the same help and app. Expected: "Split side by side, Herdr", with the help first and the app after a
    /// comma. Why: VoiceOver reads this accessible name, and the badge is not read on its own.
    @Test("the accessible name reads the help, then the app")
    func accessibleNameReadsHelpThenApp() {
        let name = AppCommandWords.accessibleName(help: "Split side by side", app: "Herdr")
        #expect(name == "Split side by side, Herdr")
    }

    /// Input: the app "Herdr" for a dimmed button whose app is not running, and "Herdr" for one whose app is not
    /// installed. Expected: "Herdr is not running." and "Herdr is not on this Mac.", each ending in a full stop. Why:
    /// the two tooltips tell a dimmed button apart, so the user knows whether to start the app or to find it.
    @Test("the not running and not installed tooltips are exact")
    func dimmedStateTooltipsAreExact() {
        #expect(AppCommandWords.notRunning(app: "Herdr") == "Herdr is not running.")
        #expect(AppCommandWords.notInstalled(app: "Herdr") == "Herdr is not on this Mac.")
    }

    /// Input: the app "Chrome" for a placed button that has no background route. Expected: "This button needs
    /// Chrome in front, so it can't work in a group." Why: the tooltip says why the button is dimmed and what to do.
    @Test("the no-route tooltip says the app must be in front")
    func noRouteTooltipIsExact() {
        let tooltip = AppCommandWords.noRoute(app: "Chrome")
        #expect(tooltip == "This button needs Chrome in front, so it can't work in a group.")
    }

    /// Input: the app "Herdr". Expected: "Herdr command", which the failure line takes through the existing "<what>
    /// failed" form, so the status menu reads "Herdr command failed". Why: the failure line names the command and
    /// never shows the tool's own output.
    @Test("the command name for the failure line is the app name and the word command")
    func commandNameForTheFailureLine() {
        #expect(AppCommandWords.commandName(app: "Herdr") == "Herdr command")
    }

    /// Input: the app "Herdr" whose installed command tool is missing. Expected: "Herdr's command tool is not on this
    /// Mac.". Why: an installed app whose tool is gone is told apart from an app that is not running.
    @Test("the missing command tool tooltip is exact")
    func toolMissingTooltipIsExact() {
        #expect(AppCommandWords.toolMissing(app: "Herdr") == "Herdr's command tool is not on this Mac.")
    }

    /// Input: the app "Herdr". Expected: "Herdr Buttons", the heading of its block in the Hidden list. Why: the heading
    /// names the app and the buttons it holds, in the same words for every app.
    @Test("the Hidden heading of an app's buttons reads the app name and Buttons")
    func appHeadingReadsTheAppAndButtons() {
        #expect(AppCommandWords.heading(app: "Herdr") == "Herdr Buttons")
    }
}
