import Testing

@testable import TouchbaraCore

/// The words of the button sheet, the Edit... button, its menu entries and the delete alert. They live in one
/// place, so the sheet and the menus read the same text.
@Suite("Button sheet words")
struct ButtonSheetWordsTests {
    /// Input: the fixed words of the sheet and of the tab's buttons. Expected: the exact text the interface
    /// gives, with the ellipsis character where it has one. Why: these words are the interface, so a changed
    /// word is a changed interface and must fail here first.
    @Test("the fixed words are the words of the interface")
    func fixedWordsMatchTheSpec() {
        #expect(ButtonSheetWords.newTitle == "New Button")
        #expect(ButtonSheetWords.editTitle == "Edit Button")
        #expect(ButtonSheetWords.newButtonTitle == "New Button…")
        #expect(ButtonSheetWords.editButtonTitle == "Edit…")
        #expect(ButtonSheetWords.editMenuTitle == "Edit Button…")
        #expect(ButtonSheetWords.deleteButtonTitle == "Delete Button…")
        #expect(ButtonSheetWords.deleteButtonName == "Delete Button")
        #expect(
            ButtonSheetWords.newButtonTooltip
                == "Make a button that opens an app or website or sends a shortcut")
        #expect(ButtonSheetWords.typeLabel == "Type")
        #expect(ButtonSheetWords.appLabel == "App")
        #expect(ButtonSheetWords.chooseAppTitle == "Choose…")
        #expect(ButtonSheetWords.chooseAppName == "Choose App")
        #expect(ButtonSheetWords.noAppChosen == "No app chosen")
        #expect(ButtonSheetWords.addressLabel == "Address")
        #expect(ButtonSheetWords.webAddressName == "Web address")
        #expect(ButtonSheetWords.addressPlaceholder == "example.com")
        #expect(ButtonSheetWords.shortcutLabel == "Shortcut")
        #expect(ButtonSheetWords.clickToRecord == "Click to record")
        #expect(ButtonSheetWords.pressTheKeys == "Press the keys…")
        #expect(ButtonSheetWords.shortcutCaption == "Click the field, then press the keys.")
        #expect(ButtonSheetWords.keysGoToFrontApp == "The keys go to the app in front.")
        #expect(ButtonSheetWords.clearShortcutName == "Clear shortcut")
        #expect(ButtonSheetWords.titleLabel == "Title")
        #expect(ButtonSheetWords.iconLabel == "Icon")
        #expect(ButtonSheetWords.previewLabel == "Preview")
        #expect(ButtonSheetWords.cancelTitle == "Cancel")
        #expect(ButtonSheetWords.addTitle == "Add")
        #expect(ButtonSheetWords.okTitle == "OK")
        #expect(ButtonSheetWords.deleteConfirmTitle == "Delete")
        #expect(
            ButtonSheetWords.deleteBody
                == "It is removed from every group. Revert brings it back until you save.")
    }

    /// Input: the notes and tooltips the sheet and the list show.
    /// Expected: the exact sentences the interface gives.
    /// Why: the moved-app note is one of them, and it is shown in the sheet itself.
    @Test("the notes and tooltips are the sentences of the interface")
    func notesAndTooltipsMatchTheSpec() {
        #expect(ButtonSheetWords.appMovedNote == "This app is not where it was. Choose it again.")
        #expect(ButtonSheetWords.builtInTooltip == "Built-in buttons cannot be changed.")
        #expect(ButtonSheetWords.configOnlyTooltip == "This button can only be changed in config.json.")
    }

    /// Input: the title "Safari". Expected: the delete question with curly quotes around the title, and the Edit
    /// tooltip the same way. Why: both sentences put the title in curly quotes, and only the title changes.
    @Test("the delete question and the Edit tooltip name the button in curly quotes")
    func titledWordsQuoteTheTitle() {
        #expect(ButtonSheetWords.deleteQuestion(title: "Safari") == "Delete the button “Safari”?")
        #expect(ButtonSheetWords.editTooltip(title: "Safari") == "Edit “Safari”")
    }

    /// Input: the copies counts 2 and 3. Expected: the caption names the count and says the changes apply to all.
    /// Input: 1 and 0 copies. Expected: no caption. Why: the caption is for a button on two or more groups.
    @Test("the copies caption names a button on two or more groups only")
    func copiesCaptionNamesTwoOrMoreGroups() {
        #expect(
            ButtonSheetWords.copiesCaption(groups: 2)
                == "This button is on 2 groups. Changes apply to all of them.")
        #expect(
            ButtonSheetWords.copiesCaption(groups: 3)
                == "This button is on 3 groups. Changes apply to all of them.")
        #expect(ButtonSheetWords.copiesCaption(groups: 1) == nil)
        #expect(ButtonSheetWords.copiesCaption(groups: 0) == nil)
    }

    /// Input: the title "Safari" at 60 points, and a shortcut text. Expected: the preview name with the whole number
    /// of points, and the shortcut name with the text, or the word "empty" when there is none. Why: the accessible
    /// names of the sheet read these values aloud.
    @Test("the preview and shortcut accessible names read their values")
    func accessibleNamesReadTheirValues() {
        #expect(ButtonSheetWords.previewName(title: "Safari", width: 60) == "Preview: Safari, 60 points")
        #expect(ButtonSheetWords.shortcutName(nil) == "Shortcut, empty")
        #expect(ButtonSheetWords.shortcutName("") == "Shortcut, empty")
        #expect(ButtonSheetWords.shortcutName("⇧⌘P") == "Shortcut, ⇧⌘P")
    }

    /// Input: each icon kind. Expected: a readable name: the preset's name for a preset symbol, "No icon", "App icon",
    /// and "Picture" for a picture, and the symbol name itself for a symbol that is not a preset. Why: the Icon row
    /// reads "Icon, <name>" to VoiceOver, so the name must say what the icon is.
    @Test("the icon name is readable for every icon kind")
    func iconNamesAreReadable() {
        #expect(ButtonSheetWords.iconName(.noIcon) == "No icon")
        #expect(ButtonSheetWords.iconName(.appIcon) == "App icon")
        #expect(ButtonSheetWords.iconName(.picture("button-x-1a2b3c4d.png")) == "Picture")
        #expect(ButtonSheetWords.iconName(.symbol("not.a.preset.symbol")) == "not.a.preset.symbol")
        let presetName = PresetIcons.sections(matching: "").flatMap(\.icons).first?.name
        let presetSymbol = PresetIcons.sections(matching: "").flatMap(\.icons).first?.symbol
        #expect(presetSymbol != nil && presetName != nil)
        if let presetSymbol, let presetName {
            #expect(ButtonSheetWords.iconName(.symbol(presetSymbol)) == presetName)
        }
    }

    /// Input: the two words of the warning line and the status line's sentence. Expected: the words of the
    /// interface, joined to the status line's sentence, so the sheet and the status line read the same text.
    /// Why: the sheet splits that sentence around its link, so its two parts never drift from it.
    @Test("the warning line's words are the words of the interface and join to the status line's sentence")
    func accessibilityWarningWordsMatchTheStatusLine() {
        #expect(ButtonSheetWords.accessibilityMissing == "Accessibility is missing:")
        #expect(ButtonSheetWords.openSettingsTitle == "Open Settings")
        #expect(
            "\(ButtonSheetWords.accessibilityMissing) \(ButtonSheetWords.openSettingsTitle)"
                == StatusProblemEntries.accessibilityText)
    }
}
