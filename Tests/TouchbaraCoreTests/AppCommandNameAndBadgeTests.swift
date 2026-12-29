import Testing

@testable import TouchbaraCore

/// A placed Split Right, the app command button of the Herdr preset `app.herdr.split-right`, as the bar draws it.
private func placedSplitRight() -> BarItem {
    BarItem(id: "app.herdr.split-right", kind: .button(.appCommand(button: "app.herdr.split-right")))
}

/// A placed Split Left, the app command button of the Rex preset `app.rex.split-left`, as the bar draws it.
private func placedSplitLeft() -> BarItem {
    BarItem(id: "app.rex.split-left", kind: .button(.appCommand(button: "app.rex.split-left")))
}

@Suite("The accessible name and the app badge of an app command button")
struct AppCommandNameAndBadgeTests {
    @Test("a placed app command is named by its help, then its app")
    func accessibleNameReadsHelpThenApp() {
        // Input: a placed Split Right, whose preset help is "Split side by side" and whose app is Herdr.
        // Expected: "Split side by side, Herdr".
        // Why: VoiceOver reads this name. The badge is not read, so the app is named here, after the help.
        #expect(AppCommandPresentation.accessibleName(for: placedSplitRight()) == "Split side by side, Herdr")
    }

    @Test("a placed app command of another app is named by that app")
    func accessibleNameNamesTheButtonsOwnApp() {
        // Input: a placed Split Left of Rex, whose preset help is "Split side by side".
        // Expected: "Split side by side, Rex".
        // Why: the app part of the name follows the button's own app, so a Rex button never says Herdr.
        #expect(AppCommandPresentation.accessibleName(for: placedSplitLeft()) == "Split side by side, Rex")
    }

    @Test("an item that is not an app command has no accessible name")
    func otherItemHasNoAccessibleName() {
        // Input: a spacer.
        // Expected: nil.
        // Why: only an app command button takes its name from its help and its app; any other item keeps its own.
        #expect(AppCommandPresentation.accessibleName(for: BarItem(id: "spacer-1", kind: .spacer)) == nil)
    }

    @Test("an app command whose preset is not known has no accessible name")
    func unknownPresetHasNoAccessibleName() {
        // Input: an app command for the button "app.herdr.unknown", which no preset holds.
        // Expected: nil.
        // Why: with no preset there are no help words, so the button's own title names it.
        let item = BarItem(id: "app.herdr.unknown", kind: .button(.appCommand(button: "app.herdr.unknown")))
        #expect(AppCommandPresentation.accessibleName(for: item) == nil)
    }

    @Test("a placed app command's badge is the icon of its own app")
    func badgeIsTheIconOfTheButtonsApp() {
        // Input: a placed Split Right of Herdr, and a placed Split Left of Rex.
        // Expected: the bundle ids "dev.herdr.app" and "com.superlogical.rex".
        // Why: the badge shows the app the command runs in, so a Rex button shows Rex's icon.
        #expect(AppCommandPresentation.badgeBundleID(for: placedSplitRight()) == "dev.herdr.app")
        #expect(AppCommandPresentation.badgeBundleID(for: placedSplitLeft()) == "com.superlogical.rex")
    }

    @Test("the badge names the app the command table runs the button in")
    func badgeMatchesTheCommandTable() throws {
        // Input: a placed Split Right, and the shipped command table's row for the same button.
        // Expected: the badge's bundle id equals the row's bundle id.
        // Why: the badge and the press must name one app, so a badge never shows an app the command does not reach.
        let row = try #require(AppCommandTable.rows.first { $0.buttonID == "app.herdr.split-right" })
        #expect(AppCommandPresentation.badgeBundleID(for: placedSplitRight()) == row.bundleID)
    }

    @Test("an item that is not an app command has no badge")
    func otherItemHasNoBadge() {
        // Input: a spacer, and a keystroke button.
        // Expected: nil for both.
        // Why: the badge marks only the app command buttons, whose commands run through the app's own route.
        let spacer = BarItem(id: "spacer-1", kind: .spacer)
        let keystroke = BarItem(id: "k", kind: .button(.keystroke(keyCode: 0, modifiers: [])))
        #expect(AppCommandPresentation.badgeBundleID(for: spacer) == nil)
        #expect(AppCommandPresentation.badgeBundleID(for: keystroke) == nil)
    }

    @Test("an app command whose preset is not known has no badge")
    func unknownPresetHasNoBadge() {
        // Input: an app command for the button "app.herdr.unknown", which no preset holds.
        // Expected: nil.
        // Why: with no preset there is no app whose icon the badge could show, so the button draws no badge.
        let item = BarItem(id: "app.herdr.unknown", kind: .button(.appCommand(button: "app.herdr.unknown")))
        #expect(AppCommandPresentation.badgeBundleID(for: item) == nil)
    }
}
