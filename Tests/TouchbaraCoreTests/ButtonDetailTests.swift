import Foundation
import Testing

@testable import TouchbaraCore

/// The detail a Functions row shows for a button: a button the user built says what it
/// does, "Opens Chrome", "Opens github.com", "Sends ⌥⌘K" or "Runs deploy.sh"; a built-in keeps "Button",
/// except the built-in app buttons, which say they open their app.
@Suite("Button detail on the Functions rows")
struct ButtonDetailTests {
    private static let keystroke = BarAction.keystroke(keyCode: 40, modifiers: [.option, .command])

    /// The detail the displayed row of `item` shows on a wide bar, where the item is drawn.
    private static func detail(of item: BarItem) throws -> String {
        let session = try EditFixtures.session(EditFixtures.config(functionKeys: [item]), width: 1200)
        let row = try #require(FunctionsListModel(session: session).displayed.first { $0.id == item.id })
        return row.detail
    }

    /// Input: a user app button for Google Chrome.app, a web button for https://www.github.com/x, a shortcut
    /// ⌥⌘K and a script /Users/me/bin/deploy.sh. Expected: "Opens Google Chrome", "Opens github.com", "Sends
    /// ⌥⌘K" and "Runs deploy.sh". Why: each kind says what the button does, the words the list is read by.
    @Test("a user-built button says what it does")
    func userBuiltButtonsSayWhatTheyDo() throws {
        let chrome = BarItem(
            id: "button-chrome",
            kind: .button(.openURL(URL(fileURLWithPath: "/Applications/Google Chrome.app"))),
            title: "Chrome", image: .appIcon)
        let github = try #require(URL(string: "https://www.github.com/x"))
        let web = BarItem(
            id: "button-github", kind: .button(.openURL(github)), title: "github.com", symbol: "globe")
        let keys = BarItem(id: "button-k", kind: .button(Self.keystroke), title: "⌥⌘K", symbol: "command")
        let script = BarItem(
            id: "button-deploy", kind: .button(.runScript(path: "/Users/me/bin/deploy.sh")), title: "deploy",
            symbol: "terminal")
        let details = try [chrome, web, keys, script].map { try Self.detail(of: $0) }
        #expect(details == ["Opens Google Chrome", "Opens github.com", "Sends ⌥⌘K", "Runs deploy.sh"])
    }

    /// Input: the built-in Esc key and the built-in previous key, from the function-key and media-key groups,
    /// and the built-in Safari and Calculator apps. Expected: "Button" for Esc and previous, "Opens Safari"
    /// and "Opens Calculator" for the apps. Why: a built-in keeps the word "Button", except an app button,
    /// which says which app it opens.
    @Test("built-in buttons keep Button, and the built-in app buttons say which app they open")
    func builtInDetails() throws {
        let keys = try EditFixtures.session(ConfigDocument.defaults, width: 1400)
        let media = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.mediaKeys.id, width: 1400)
        let keyRows = FunctionsListModel(session: keys).displayed
        let mediaRows = FunctionsListModel(session: media).displayed
        let esc = try #require(keyRows.first { $0.id == "esc" })
        let previous = try #require(mediaRows.first { $0.id == "previous" })
        let safari = try #require(mediaRows.first { $0.id == "safari" })
        let calculator = try #require(mediaRows.first { $0.id == "calculator" })
        #expect(esc.detail == "Button")
        #expect(previous.detail == "Button")
        #expect(safari.detail == "Opens Safari")
        #expect(calculator.detail == "Opens Calculator")
    }

    /// Input: an app preset keystroke with the id "app.chrome.new-tab" and a mail link. Expected: "Button"
    /// for each. Why: a preset owns its button, and a link from a hand edit is not one the builder says the
    /// words of.
    @Test("a preset button and a mail link keep Button")
    func nonEditableButtonsKeepButton() throws {
        let preset = BarItem(id: "app.chrome.new-tab", kind: .button(Self.keystroke), title: "New Tab")
        let mailto = try #require(URL(string: "mailto:me@example.com"))
        let mail = BarItem(id: "button-mail", kind: .button(.openURL(mailto)), title: "Mail")
        let details = try [preset, mail].map { try Self.detail(of: $0) }
        #expect(details == ["Button", "Button"])
    }

    /// Input: a user-built Type Text button with the text "Approve", one with a 31 character text, and a Run Steps
    /// button with one step and one with four steps. Expected: "Types “Approve”", the 31 characters cut to their
    /// first 30 and an ellipsis, "Runs 1 step" and "Runs 4 steps". Why: the Functions row says what a macro button
    /// does, and a long text is cut so the row stays short.
    @Test("a user-built Type Text or Run Steps button says what it does")
    func macroButtonsSayWhatTheyDo() throws {
        let typed = BarItem(id: "button-type", kind: .button(.typeText("Approve")), title: "Approve")
        let long = String(repeating: "a", count: 31)
        let longTyped = BarItem(id: "button-long", kind: .button(.typeText(long)), title: "Long")
        let wait = MacroStep.wait(milliseconds: 300)
        let one = BarItem(id: "button-run-1", kind: .button(.steps([wait])), title: "One")
        let four = BarItem(
            id: "button-run-4", kind: .button(.steps(Array(repeating: wait, count: 4))), title: "Four")
        #expect(try Self.detail(of: typed) == "Types “Approve”")
        #expect(try Self.detail(of: longTyped) == "Types “" + String(repeating: "a", count: 30) + "…”")
        #expect(try Self.detail(of: one) == "Runs 1 step")
        #expect(try Self.detail(of: four) == "Runs 4 steps")
    }

    /// Input: four user shortcuts 100 points wide on a 328 point bar, where only the first is drawn.
    /// Expected: the first row reads "Sends ⌥⌘K" and the three dropped rows read "Not shown: bar full". Why:
    /// a dropped row says the bar is full, even for a user button, and a drawn one says what it does.
    @Test("a dropped user button says the bar is full")
    func droppedUserButtonSaysBarFull() throws {
        let items = (1...4).map {
            BarItem(id: "button-k\($0)", kind: .button(Self.keystroke), title: "K\($0)", width: .fixed(100))
        }
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: items), layer: PrebuiltGroups.functionKeys.id, width: 328)
        let rows = FunctionsListModel(session: session).displayed
        #expect(rows.prefix(1).map(\.detail) == ["Sends ⌥⌘K"])
        #expect(rows.dropFirst().prefix(3).allSatisfy { $0.detail == "Not shown: bar full" })
    }

    /// Input: a user shortcut held in Hidden, in the unused list. Expected: the Hidden row reads "Sends ⌥⌘K".
    /// Why: a button waiting in Hidden says what it does as well as one on the bar.
    @Test("a user button in Hidden says what it does")
    func hiddenUserButtonSaysWhatItDoes() throws {
        let item = BarItem(id: "button-k", kind: .button(Self.keystroke), title: "K")
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [], unused: [item]), width: 1200)
        let model = FunctionsListModel(session: session)
        let row = try #require(model.hidden.first { $0.id == "button-k" })
        #expect(row.detail == "Sends ⌥⌘K")
    }
}
