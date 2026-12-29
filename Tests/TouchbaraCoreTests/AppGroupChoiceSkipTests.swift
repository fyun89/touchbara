import Testing

@testable import TouchbaraCore

private typealias Fixtures = AppGroupChoiceFixtures

/// The places that read a saved choice skip a copy the choice may not take, as they skip a group the file lacks: the
/// main view, the pin of an app, the holding-fn choice and the Secondary Group. Each falls back to the first group the
/// choice may take, and the last step falls back to the first group even when that group is a copy.
@Suite("Saved choices skip a copy the choice may not take")
struct AppGroupChoiceSkipTests {
    /// The copy of Chrome, holding one of Chrome's own buttons, so Chrome's buttons work only while Chrome is in front.
    private func chromeCopy() throws -> BarGroup {
        Fixtures.chromeCopy([try Fixtures.chromeButton()])
    }

    /// Input: the saved main view is Chrome's copy, which is the first group, and media keys follows. Expected: the
    /// bar shows media keys. Why: the copy may not be the Default Group, so the first group the bar may show is used.
    @Test("a saved main view that is a copy the bar may not show is skipped for the first usable group")
    func aSavedCopyIsSkippedForTheFirstUsableGroup() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(groups: Fixtures.copyFirst(chrome), mainView: chrome.id)
        #expect(MainView.resolve(in: document) == Fixtures.mediaKeys, "the first usable group is shown")
    }

    /// Input: the saved main view is function keys, an ordinary group, and a copy comes first. Expected: function keys
    /// is kept. Why: an ordinary group is still a choice the saved value may name.
    @Test("a saved main view that is an ordinary group is kept, even when a copy comes first")
    func aSavedOrdinaryGroupIsKept() throws {
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(try chromeCopy()), mainView: Fixtures.functionKeys)
        #expect(MainView.resolve(in: document) == Fixtures.functionKeys)
    }

    /// Input: no saved main view, and a copy comes first. Expected: the bar shows media keys. Why: with no saved
    /// value, the fallback is the first group the bar may show, and the copy is not that group.
    @Test("with no saved main view the first usable group is used, not a copy that comes first")
    func withNoSavedMainViewTheFirstUsableGroupIsUsed() throws {
        let document = ConfigDocument(groups: Fixtures.copyFirst(try chromeCopy()))
        #expect(MainView.resolve(in: document) == Fixtures.mediaKeys)
    }

    /// Input: the only group is Chrome's copy, saved as the main view or not. Expected: the copy is shown. Why: when
    /// no group may be the main view, the last step uses the first group even though it is a copy.
    @Test("when no group may be the main view, the first group is used even when it is a copy")
    func theLastStepIsTheFirstGroupEvenWhenItIsACopy() throws {
        let chrome = try chromeCopy()
        #expect(MainView.resolve(in: ConfigDocument(groups: [chrome])) == chrome.id)
        #expect(MainView.resolve(in: ConfigDocument(groups: [chrome], mainView: chrome.id)) == chrome.id)
    }

    /// Input: Safari's pin names Chrome's copy, and the main view is media keys. Expected: Safari has no saved choice,
    /// and it shows media keys. Why: a pin for one app may name only a group that may be pinned for that app.
    @Test("a pin for Safari that names Chrome's copy is read as no pin, so Safari shows the main view")
    func aPinOfAnotherAppsCopyIsNoChoice() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys,
            appMainViews: [Fixtures.safariID: chrome.id.rawValue])
        #expect(MainView.savedChoice(in: document, bundleID: Fixtures.safariID, app: nil) == nil)
        let front = MainView.resolve(in: document, frontBundleID: Fixtures.safariID, app: nil)
        #expect(front == Fixtures.mediaKeys)
    }

    /// Input: Chrome's pin names Chrome's own copy. Expected: the pin is kept. Why: the copy may be pinned for the
    /// app it carries.
    @Test("a pin for Chrome that names Chrome's own copy is kept")
    func aPinOfTheCopysOwnAppIsKept() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys,
            appMainViews: [Fixtures.chromeID: chrome.id.rawValue])
        let chromePreset = try #require(AppPresets.preset(for: Fixtures.chromeID))
        let saved = MainView.savedChoice(in: document, bundleID: Fixtures.chromeID, app: chromePreset)
        #expect(saved == chrome.id)
    }

    /// Input: holding fn names Chrome's copy, and function keys is on the bar. Expected: holding fn shows function
    /// keys. Why: a copy the bar may not show for holding fn is skipped like a missing group.
    @Test("holding fn that names a copy the bar may not show falls back to Function Keys")
    func aHoldFnCopyFallsBackToFunctionKeys() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(groups: Fixtures.copyFirst(chrome), fnHold: .group(chrome.id))
        #expect(BarViews(document: document, frontBundleID: nil).fnHold == .group(Fixtures.functionKeys))
    }

    /// Input: holding fn names Chrome's copy, and no function keys group is on the bar. Expected: holding fn shows the
    /// next group. Why: with no usable function keys group, a skipped choice falls to the next group, as a missing one.
    @Test("holding fn that names a copy shows the next group when Function Keys is not on the bar")
    func aHoldFnCopyWithoutFunctionKeysIsTheNextGroup() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(groups: [chrome, PrebuiltGroups.mediaKeys], fnHold: .group(chrome.id))
        #expect(BarViews(document: document, frontBundleID: nil).fnHold == .nextGroup)
    }

    /// Input: holding fn names media keys, an ordinary group. Expected: holding fn keeps media keys. Why: an ordinary
    /// group is still a choice the stored value may name.
    @Test("holding fn that names an ordinary group keeps it")
    func aHoldFnOrdinaryGroupIsKept() throws {
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(try chromeCopy()), fnHold: .group(Fixtures.mediaKeys))
        #expect(BarViews(document: document, frontBundleID: nil).fnHold == .group(Fixtures.mediaKeys))
    }

    /// Input: holding fn names Chrome's copy, and the holding-fn pop-up is built. Expected: the pop-up selects the
    /// choice that holding fn shows, which is function keys. Why: the menu and the bar read the same choice.
    @Test("the holding fn pop-up selects the choice the bar acts on, not the copy the file names")
    func theHoldFnPopUpSelectsTheFallback() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(groups: Fixtures.copyFirst(chrome), fnHold: .group(chrome.id))
        let model = BarSettingsModel(document: document, keptChoice: .one)
        #expect(model.fnHold.selected == .group(Fixtures.functionKeys))
    }

    /// Input: App Group is chosen with a kept Secondary Group of media keys. Expected: media keys comes back as the
    /// Secondary Group. Why: a kept group that may be shown is restored, as before the rule.
    @Test("App Group brings back the kept Secondary Group when it may be shown")
    func aKeptSecondaryGroupIsRestored() throws {
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(try chromeCopy()), secondaryGroup: Fixtures.mediaKeys,
            appViewsTakeOver: false)
        let choice = DefaultGroupOperation.choosing(.appGroup, in: document)
        #expect(choice == .chooseAppGroup(secondary: Fixtures.mediaKeys))
    }

    /// Input: App Group is chosen with a kept Secondary Group that is a copy, and function keys is on the bar.
    /// Expected: function keys is the Secondary Group. Why: a kept copy is skipped, and the fallback is function keys.
    @Test("App Group skips a kept Secondary Group that is a copy, and falls back to Function Keys")
    func aKeptCopyIsSkippedForFunctionKeys() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(chrome), secondaryGroup: chrome.id, appViewsTakeOver: false)
        let choice = DefaultGroupOperation.choosing(.appGroup, in: document)
        #expect(choice == .chooseAppGroup(secondary: Fixtures.functionKeys))
    }

    /// Input: App Group is chosen with a kept copy and no function keys group, and media keys follows the copy.
    /// Expected: media keys is the Secondary Group. Why: with no function keys, the first usable group is the fallback.
    @Test("App Group falls back to the first usable group when Function Keys is not on the bar")
    func aKeptCopyWithoutFunctionKeysFallsBackToTheFirstUsableGroup() throws {
        let chrome = try chromeCopy()
        let groups = [chrome, PrebuiltGroups.mediaKeys]
        let document = ConfigDocument(groups: groups, secondaryGroup: chrome.id, appViewsTakeOver: false)
        let choice = DefaultGroupOperation.choosing(.appGroup, in: document)
        #expect(choice == .chooseAppGroup(secondary: Fixtures.mediaKeys))
    }

    /// Input: App Group is chosen and the only group is a copy. Expected: the copy is the Secondary Group. Why: the
    /// last step uses the first group even when it is a copy, so the bar still shows a group.
    @Test("the Secondary Group's last step is the first group, even when it is a copy")
    func theSecondaryLastStepIsTheFirstGroup() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(groups: [chrome], secondaryGroup: chrome.id, appViewsTakeOver: false)
        let choice = DefaultGroupOperation.choosing(.appGroup, in: document)
        #expect(choice == .chooseAppGroup(secondary: chrome.id))
    }

    /// Input: a hand-edited file whose main view, Secondary Group, holding fn and the pin of Safari all name Chrome's
    /// copy, written by `encoded()` and read back with the one reader. Expected: the read raises no warning, and each
    /// of the four fields keeps the copy's id. Why: the reader checks only the form of a group id, so a copy it may not
    /// take is silent as an ordinary group is, and the skip belongs to the places that read the saved choice.
    @Test("a copy named by every saved choice is read with no warning")
    func aCopyNamedByEveryChoiceIsReadWithNoWarning() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(chrome), mainView: chrome.id, secondaryGroup: chrome.id,
            appMainViews: [Fixtures.safariID: chrome.id.rawValue], appViewsTakeOver: false,
            fnHold: .group(chrome.id))
        let parsed = try #require(WarningFixtures.parsedFile(try document.encoded()))
        #expect(parsed.warnings.isEmpty, "the read warned about \(parsed.warnings)")
        #expect(parsed.config.mainView == chrome.id, "the stored main view is read back untouched")
        #expect(parsed.config.secondaryGroup == chrome.id, "the stored Secondary Group is untouched")
        #expect(parsed.config.fnHold == .group(chrome.id), "the stored holding-fn choice is untouched")
        #expect(
            parsed.config.appMainViews[Fixtures.safariID] == chrome.id.rawValue,
            "Safari's pin is read back untouched"
        )
    }
}
