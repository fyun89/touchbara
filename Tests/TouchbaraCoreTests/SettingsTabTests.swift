import Testing

@testable import TouchbaraCore

/// The tabs of the Settings window: the order they come in, the names and SF Symbols of their toolbar
/// buttons, and how a value stored in user defaults becomes the tab the window opens on.
@Suite("Settings window tabs")
struct SettingsTabTests {
    /// Input: `SettingsTab.allCases`. Expected: exactly five tabs, in the order general, appearance, functions,
    /// integrations, advanced. Why: the window builds one toolbar button per case in this order, so the case order
    /// is the order the user sees the tabs in. Advanced is the fifth tab, added at the end.
    @Test("the five tabs come in the order general, appearance, functions, integrations, advanced")
    func tabsComeInOrder() {
        #expect(SettingsTab.allCases.count == 5)
        #expect(SettingsTab.allCases == [.general, .appearance, .functions, .integrations, .advanced])
    }

    /// Input: every case, read as its `title`. Expected: "General", "Appearance", "Functions", "Integrations" and
    /// "Advanced", in that order. Why: the title is the window title and the toolbar label of a tab, so it is a
    /// word the user reads, not the raw value.
    @Test("the tab titles are General, Appearance, Functions, Integrations and Advanced")
    func tabTitlesAreTheWordsTheUserReads() {
        #expect(
            SettingsTab.allCases.map(\.title) == [
                "General", "Appearance", "Functions", "Integrations", "Advanced"
            ])
    }

    /// Input: every case, read as its `symbolName`. Expected: "gearshape", "paintbrush", "rectangle.3.group",
    /// "puzzlepiece.extension" and "gearshape.2", in that order. Why: the toolbar style draws a symbol above each
    /// label, and each tab has one symbol of its own.
    @Test(
        "the tab symbols are gearshape, paintbrush, rectangle.3.group, puzzlepiece.extension and gearshape.2")
    func tabSymbolsMatchTheDesign() {
        let symbols = SettingsTab.allCases.map(\.symbolName)
        #expect(
            symbols == [
                "gearshape", "paintbrush", "rectangle.3.group", "puzzlepiece.extension", "gearshape.2"
            ])
    }

    /// Input: every case, read as its `rawValue`. Expected: "general", "appearance", "functions", "integrations" and
    /// "advanced". Why: the raw value is the text stored in user defaults, and a stable lowercase name
    /// keeps that text readable in a hand-edited defaults file.
    @Test("the raw values are the lowercase tab names")
    func rawValuesAreTheLowercaseNames() {
        let names = SettingsTab.allCases.map(\.rawValue)
        #expect(names == ["general", "appearance", "functions", "integrations", "advanced"])
    }

    /// Input: `resolve(stored: nil)`, which is what user defaults give when the window has never been open.
    /// Expected: `.general`. Why: a user who never chose a tab has no stored tab, so the first
    /// open shows the first tab.
    @Test("no stored tab gives General")
    func noStoredTabGivesGeneral() {
        #expect(SettingsTab.resolve(stored: nil) == .general)
    }

    /// Input: `resolve(stored: "")`, an empty value in defaults. Expected: `.general`. Why: empty text names no
    /// tab, and a tab named by nothing is the first tab, so the window opens where a first open would.
    @Test("an empty stored tab gives General")
    func emptyStoredTabGivesGeneral() {
        #expect(SettingsTab.resolve(stored: "") == .general)
    }

    /// Input: `resolve(stored: "bogus")`, text that matches no tab. Expected: `.general`. Why: a value from a
    /// newer build, a hand edit or a typo must not stop the window from opening; the first tab is the safe
    /// place to land.
    @Test("an unknown stored tab gives General")
    func unknownStoredTabGivesGeneral() {
        #expect(SettingsTab.resolve(stored: "bogus") == .general)
    }

    /// Input: `resolve(stored: "Functions")`, the right word in the wrong case. Expected: `.general`. Why:
    /// stored text is matched exactly, so a value the app never wrote is treated as unknown rather than
    /// repaired, and the user lands on the first tab.
    @Test("a stored tab with the wrong case gives General")
    func wronglyCasedStoredTabGivesGeneral() {
        #expect(SettingsTab.resolve(stored: "Functions") == .general)
    }

    /// Input: every case, passed through `resolve(stored:)` as its own raw value. Expected: the tab it came
    /// from, for all four. Why: the window stores the raw value when the user picks a tab and reads it back on
    /// the next open, so a value the app writes must come back as the tab it was written for.
    @Test("every tab comes back from the value the app stores for it")
    func everyStoredValueComesBackAsItsTab() {
        for tab in SettingsTab.allCases {
            #expect(SettingsTab.resolve(stored: tab.rawValue) == tab, "\(tab.rawValue)")
        }
    }

    /// Input: `SettingsTab.defaultTab` and `SettingsTab.lastTabKey`. Expected: `.general` and
    /// "settingsLastTab". Why: the first open shows General, and the key is the one user defaults stores the
    /// last chosen tab under, so the two names are shared with the app rather than kept inside the window.
    @Test("the first open is General and the stored tab lives under the key settingsLastTab")
    func defaultTabAndStoredTabKey() {
        #expect(SettingsTab.defaultTab == .general)
        #expect(SettingsTab.lastTabKey == "settingsLastTab")
    }
}

/// The status menu item that opens the Settings window: the words on it and its key equivalent.
@Suite("Settings menu entry")
struct SettingsMenuEntryTests {
    /// Input: `SettingsMenuEntry.title`. Expected: "Settings" followed by the single character U+2026, and no
    /// three dots. Why: macOS names a menu item that opens a window with one ellipsis character, and three
    /// dots would show as a longer mark than the system uses.
    @Test("the menu title is Settings with one ellipsis character")
    func menuTitleEndsInOneEllipsisCharacter() {
        #expect(SettingsMenuEntry.title == "Settings\u{2026}")
        #expect(SettingsMenuEntry.title.unicodeScalars.last == "\u{2026}".unicodeScalars.first)
        #expect(!SettingsMenuEntry.title.hasSuffix("..."))
    }

    /// Input: `SettingsMenuEntry.keyEquivalent`. Expected: ",". Why: Command-comma opens the Settings window in
    /// a Mac app, and the key is the character the menu shows next to the title.
    @Test("the menu item is keyed to Command-comma")
    func menuKeyEquivalentIsComma() {
        #expect(SettingsMenuEntry.keyEquivalent == ",")
    }
}
