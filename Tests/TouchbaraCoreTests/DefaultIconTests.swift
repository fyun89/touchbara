import Testing

@testable import TouchbaraCore

@Suite("Default icon per button type")
struct DefaultIconTests {
    /// Input: the default icon of Open App. Expected: the app's own icon, with no symbol. Why: an app button shows the
    /// app it opens, so a new one is recognisable at a glance.
    @Test("Open App starts with the app's own icon")
    func openAppStartsWithTheAppIcon() {
        #expect(DefaultIcon.openApp == .appIcon)
    }

    /// Input: the default icon of Open Website. Expected: the globe symbol.
    /// Why: each button type has one fixed default icon, and the globe is the one for a website.
    @Test("Open Website starts with the globe symbol")
    func openWebsiteStartsWithTheGlobe() {
        #expect(DefaultIcon.openWebsite == .symbol("globe"))
    }

    /// Input: the default icon of Send Shortcut. Expected: the command symbol.
    /// Why: each button type has one fixed default icon, and the command symbol is the one for a shortcut.
    @Test("Send Shortcut starts with the command symbol")
    func sendShortcutStartsWithCommand() {
        #expect(DefaultIcon.sendShortcut == .symbol("command"))
    }

    /// Input: the default icon of Run Script. Expected: the terminal symbol.
    /// Why: each button type has one fixed default icon, and the terminal symbol is the one for a script.
    @Test("Run Script starts with the terminal symbol")
    func runScriptStartsWithTerminal() {
        #expect(DefaultIcon.runScript == .symbol("terminal"))
    }

    /// Input: the three default symbols, and the symbols of the preset list. Expected: each default symbol is in the
    /// list. Why: the icon popover selects the icon a button has, so a default missing from the list would show as no
    /// choice at all.
    @Test("every default symbol is in the preset list")
    func everyDefaultSymbolIsAPresetIcon() {
        let presetSymbols = Set(PresetIcons.all.map(\.symbol))
        let defaults = [DefaultIcon.openWebsite, .sendShortcut, .runScript].compactMap(symbolName(of:))
        #expect(defaults == ["globe", "command", "terminal"])
        #expect(defaults.allSatisfy { presetSymbols.contains($0) })
    }

    /// The SF Symbol name of an icon that is a symbol, or nil for the app icon.
    private func symbolName(of icon: DefaultIcon) -> String? {
        if case .symbol(let name) = icon {
            return name
        }
        return nil
    }
}
