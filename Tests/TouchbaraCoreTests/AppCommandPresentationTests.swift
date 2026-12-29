import Testing

@testable import TouchbaraCore

/// A placed Split Right, as a group may hold it after a hand edit: under `id`, with the symbol and width given.
/// The kind is the app command of the preset `app.herdr.split-right`.
private func placedSplitRight(
    id: String = "app.herdr.split-right", symbol: String? = nil, width: ItemWidth? = nil
) -> BarItem {
    BarItem(
        id: id, kind: .button(.appCommand(button: "app.herdr.split-right")), symbol: symbol, width: width)
}

/// A reading of an app that is on this Mac with its tool at its path and runs, which is the one state that works.
private let working = AppCommandReading(installation: .installed, running: true)

/// The five Herdr rows, each offered. The shipped table offers no row yet, so a test that asks for the words of a
/// placed button passes these rows, and its reading and key decide the words.
private let offeredRows = AppCommandFixtures.offeredHerdrRows

@Suite("What the bar shows for an app command button")
struct AppCommandPresentationTests {
    @Test("a placed app command takes its id and symbol from its preset, and keeps the width the config sets")
    func placedButtonTakesPresetValues() throws {
        // Input: a placed Split Right under the id "stale", with the symbol "star" and 120 points.
        // Expected: the id and symbol of the preset, the 120 points the config sets, and the same kind.
        // Why: a hand-edited id or symbol must not change what the preset draws. The width is the user's: a resize
        // writes it, so the bar draws the width the config holds.
        let preset = try #require(AppPresets.button(id: "app.herdr.split-right"))
        let resolved = AppCommandPresentation.resolved(
            placedSplitRight(id: "stale", symbol: "star", width: .fixed(120)))
        #expect(resolved.id == preset.item.id)
        #expect(resolved.symbol == preset.item.symbol)
        #expect(resolved.explicitWidth == ItemWidth.fixed(120))
        #expect(resolved.kind == placedSplitRight().kind)
    }

    @Test("a placed item that is not an app command comes back unchanged")
    func otherItemIsUnchanged() {
        // Input: a spacer with the id "spacer-1".
        // Expected: the spacer as it was.
        // Why: only an app command button takes its values from a preset.
        let spacer = BarItem(id: "spacer-1", kind: .spacer)
        #expect(AppCommandPresentation.resolved(spacer) == spacer)
    }

    @Test("an app command whose preset is not known comes back unchanged")
    func unknownPresetIsUnchanged() {
        // Input: an app command for the button "app.herdr.unknown", which no preset holds.
        // Expected: the item as it was.
        // Why: with no preset there is no id, symbol or width to take, so the stored values stay.
        let item = BarItem(
            id: "app.herdr.unknown", kind: .button(.appCommand(button: "app.herdr.unknown")),
            width: .fixed(90))
        #expect(AppCommandPresentation.resolved(item) == item)
    }

    @Test("the button of an app command item is its button id, and another item has none")
    func buttonOfItem() {
        // Input: a placed Split Right, and a spacer.
        // Expected: "app.herdr.split-right", and nil.
        // Why: the button id is the key the reading and the keys file are read by.
        #expect(AppCommandPresentation.button(of: placedSplitRight()) == "app.herdr.split-right")
        #expect(AppCommandPresentation.button(of: BarItem(id: "spacer-1", kind: .spacer)) == nil)
    }

    @Test("a placed app command's help names its help and its app")
    func helpNamesTheApp() {
        // Input: a placed Split Right.
        // Expected: "Split side by side in Herdr".
        // Why: the preset's help, with the app it runs in, is the tooltip and the detail of the button.
        #expect(AppCommandPresentation.help(for: placedSplitRight()) == "Split side by side in Herdr")
    }

    @Test("an item that is not an app command has no app command help")
    func otherItemHasNoHelp() {
        // Input: a spacer.
        // Expected: nil.
        // Why: only app command buttons take the words of their app.
        #expect(AppCommandPresentation.help(for: BarItem(id: "spacer-1", kind: .spacer)) == nil)
    }

    @Test("an app command whose preset is not known has no help")
    func unknownPresetHasNoHelp() {
        // Input: an app command for the button "app.herdr.unknown", which no preset holds.
        // Expected: nil.
        // Why: with no preset there are no words to show.
        let item = BarItem(id: "app.herdr.unknown", kind: .button(.appCommand(button: "app.herdr.unknown")))
        #expect(AppCommandPresentation.help(for: item) == nil)
    }

    @Test("a button whose app is not on this Mac is dimmed with the not-installed words")
    func notInstalledDimsWithWords() {
        // Input: a placed Split Right, a key that is a command, and an app that is not on this Mac.
        // Expected: "Herdr is not on this Mac."
        // Why: the tooltip gives the reason the button is dimmed.
        let reading = AppCommandReading(installation: .notInstalled, running: false)
        let sentence = AppCommandPresentation.blockedSentence(
            for: placedSplitRight(), key: .shippedDefault, reading: reading, rows: offeredRows)
        #expect(sentence == "Herdr is not on this Mac.")
    }

    @Test("a button whose app is installed but stopped is dimmed with the not-running words")
    func notRunningDimsWithWords() {
        // Input: a placed Split Right, a key that is a command, and an installed app that is not running.
        // Expected: "Herdr is not running."
        // Why: the tooltip tells the user that starting the app is the fix.
        let reading = AppCommandReading(installation: .installed, running: false)
        let sentence = AppCommandPresentation.blockedSentence(
            for: placedSplitRight(), key: .shippedDefault, reading: reading, rows: offeredRows)
        #expect(sentence == "Herdr is not running.")
    }

    @Test("a button whose tool is missing is dimmed with the tool-missing words")
    func toolMissingDimsWithWords() {
        // Input: a placed Split Right, a key that is a command, and an installed app whose tool is missing.
        // Expected: "Herdr's command tool is not on this Mac."
        // Why: the app is there, so the tooltip must name the tool and not the app.
        let reading = AppCommandReading(installation: .toolMissing, running: true)
        let sentence = AppCommandPresentation.blockedSentence(
            for: placedSplitRight(), key: .shippedDefault, reading: reading, rows: offeredRows)
        #expect(sentence == "Herdr's command tool is not on this Mac.")
    }

    @Test("a button whose key is not a command is dimmed with the no-route words")
    func keyNotACommandDimsWithNoRouteWords() {
        // Input: a placed Split Right whose key the keys file gives to another command, and a working app.
        // Expected: "This button needs Herdr in front, so it can't work in a group."
        // Why: a key outside the table cannot run, so the button shows the same reason as a button with no route.
        let sentence = AppCommandPresentation.blockedSentence(
            for: placedSplitRight(), key: .outsideSet("pane.close"), reading: working, rows: offeredRows)
        #expect(sentence == "This button needs Herdr in front, so it can't work in a group.")
    }

    @Test("a button that works has no blocked words")
    func workingButtonHasNoWords() {
        // Input: a placed Split Right, a key that is a command, and a working app.
        // Expected: nil.
        // Why: a button that works is not dimmed, so its tooltip shows no reason.
        #expect(
            AppCommandPresentation.blockedSentence(
                for: placedSplitRight(), key: .shippedDefault, reading: working, rows: offeredRows) == nil)
    }

    @Test("an item that is not an app command is never dimmed by this rule")
    func otherItemIsNeverBlocked() {
        // Input: a spacer, with an app that is not on this Mac.
        // Expected: nil.
        // Why: the rule decides only app command buttons.
        let reading = AppCommandReading(installation: .notInstalled, running: false)
        let spacer = BarItem(id: "spacer-1", kind: .spacer)
        #expect(
            AppCommandPresentation.blockedSentence(for: spacer, key: .shippedDefault, reading: reading) == nil
        )
    }
}
