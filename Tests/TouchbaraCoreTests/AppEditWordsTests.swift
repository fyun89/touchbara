import Testing

@testable import TouchbaraCore

/// The words Edit Bar shows for the tabs it opens: the line of an app tab that holds no copy yet,
/// the line of the app's own copy, the line of a locked app tab, the sentence about the buttons left off the
/// bar, the hover line of a swap and the refusal at a full list. Every sentence lives in one place, so the
/// popup under the tabs, the tiles and the refusal all say the same thing, and `AppEditWords.line(for:...)`
/// is the one place that picks a line from the entry Edit Bar opens.
///
/// The texts are pinned here character for character, and the group count is read from `GroupLimits` and never
/// typed. Everything here is pure: no session, no clock and no file.
@Suite("The words Edit Bar shows for an app tab, its copy and a locked app tab")
struct AppEditWordsTests {
    /// Input: the app "Chrome" in front and the copy name "Chrome", which the save takes when the app's own name
    /// is free. Expected: `Saves as a new group, "Chrome", used while Chrome is in front.` Why: the line says
    /// which group Done writes and which app that copy serves, before anything is saved.
    @Test("the new copy line names the group the save writes and the app in front")
    func theNewCopyLineNamesTheGroupAndTheApp() {
        let line = AppEditWords.newCopy(appName: "Chrome", copyName: "Chrome")
        #expect(line == "Saves as a new group, \"Chrome\", used while Chrome is in front.")
    }

    /// Input: the app "Chrome" in front and the copy name "Chrome 2", which the save takes when another group
    /// holds "Chrome". Expected: `Saves as a new group, "Chrome 2", used while Chrome is in front.` Why: the
    /// quoted name is the copy's and the name after "used while" is the app's, so the two may differ.
    @Test("the new copy line quotes the copy's own name beside the app's name")
    func theNewCopyLineQuotesTheCopyNameBesideTheAppName() {
        let line = AppEditWords.newCopy(appName: "Chrome", copyName: "Chrome 2")
        #expect(line == "Saves as a new group, \"Chrome 2\", used while Chrome is in front.")
    }

    /// Input: every preset of `AppPresets.all` in turn, as the app in front and as the copy's name. Expected:
    /// the one sentence with that app's name in both places. Why: the line is one sentence for every app, so no
    /// app carries its own wording.
    @Test("every app preset gets its own new copy line", arguments: AppPresets.all)
    func everyAppPresetGetsItsOwnNewCopyLine(preset: AppPreset) {
        let expected = "Saves as a new group, \"\(preset.name)\", used while \(preset.name) is in front."
        #expect(AppEditWords.newCopy(appName: preset.name, copyName: preset.name) == expected)
    }

    /// Input: the app "Chrome" in front and the app's own copy open. Expected: `Chrome's own group is open.
    /// Changes are saved there.` Why: the copy is where the edits go, so the line says the changes land there
    /// and not in the app's built-in view.
    @Test("the open copy's line says where the changes are saved")
    func theOpenCopyLineSaysWhereTheChangesAreSaved() {
        let line = AppEditWords.ownGroup(appName: "Chrome")
        #expect(line == "Chrome's own group is open. Changes are saved there.")
    }

    /// Input: the app "Chrome" in front and the group list full, which locks the app tab. Expected: `All N
    /// groups are in use. Delete a group in Settings to change Chrome's buttons.`, N read from `GroupLimits`.
    /// Why: the line gives the reason the tab has nothing to change and the place that frees a group.
    @Test("the locked line counts the groups the limit allows and says where to free one")
    func theLockedLineCountsTheGroupsAndSaysWhereToFreeOne() {
        let expected =
            "All \(GroupLimits.countRange.upperBound) groups are in use. "
            + "Delete a group in Settings to change Chrome's buttons."
        #expect(AppEditWords.locked(appName: "Chrome") == expected)
    }

    /// Input: three buttons left off the bar, one of them and two. Expected: `3 buttons are not on the bar. Drag
    /// one onto a button to swap.`, the same with `1 button is ...` and with `2 buttons are ...`. Why: the
    /// sentence counts the buttons the bar leaves out and takes the singular with one.
    @Test("the leftovers sentence counts the buttons and takes the singular with one")
    func theLeftoversSentenceCountsTheButtonsAndTakesTheSingular() {
        let three = "3 buttons are not on the bar. Drag one onto a button to swap."
        let one = "1 button is not on the bar. Drag one onto a button to swap."
        let two = "2 buttons are not on the bar. Drag one onto a button to swap."
        #expect(AppEditWords.leftovers(count: 3) == three)
        #expect(AppEditWords.leftovers(count: 1) == one)
        #expect(AppEditWords.leftovers(count: 2) == two)
    }

    /// Input: nothing left off the bar, and a negative count, which no bar holds. Expected: nil for both. Why:
    /// the popup shows no sentence when the bar holds every button, and a count no bar can hold shows none too.
    @Test("the leftovers sentence is nil when no button is left off the bar")
    func theLeftoversSentenceIsNilWhenNoButtonIsLeftOffTheBar() {
        #expect(AppEditWords.leftovers(count: 0) == nil)
        #expect(AppEditWords.leftovers(count: -1) == nil)
    }

    /// Input: a tile that hovers the button a swap would replace, whose title is "Back". Expected: `Release to
    /// swap with Back.` Why: the hover names the button the drop would take over, so the user knows what the
    /// drop does before it is made.
    @Test("the swap line names the button the drop would replace")
    func theSwapLineNamesTheButtonTheDropWouldReplace() {
        let line = AppEditWords.swap(with: "Back")
        #expect(line == "Release to swap with Back.")
    }

    /// Input: the refusal shown at a full list. Expected: `Up to N groups.` with N read from `GroupLimits`, and
    /// the very text of `GroupControls.fullListNote`. Why: the Functions tab and Edit Bar refuse an add with one
    /// sentence, so the two surfaces cannot disagree about the limit.
    @Test("the full list refusal is the sentence the group controls show")
    func theFullListRefusalIsTheSentenceTheGroupControlsShow() {
        let expected = "Up to \(GroupLimits.countRange.upperBound) groups."
        #expect(AppEditWords.fullList == expected)
        #expect(AppEditWords.fullList == GroupControls.fullListNote)
    }

    /// Input: an app tab entry for Chrome and no button left off the bar. Expected: the new copy line alone, with
    /// no second sentence after it. Why: with every button on the bar there is nothing else to say under the
    /// tabs.
    @Test("an app tab line is the new copy line alone with no leftovers")
    func anAppTabLineIsTheNewCopyLineAloneWithNoLeftovers() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let expected = "Saves as a new group, \"Chrome\", used while Chrome is in front."
        let line = AppEditWords.line(
            for: .appTab(chrome), appName: "Chrome", copyName: "Chrome", leftoverCount: 0, isLocked: false)
        #expect(line == expected)
    }

    /// Input: an app tab entry for Chrome and three buttons left off the bar. Expected: the new copy line, one
    /// space, then the sentence about the three buttons. Why: the popup holds both facts on one line, and one
    /// space is what keeps the two sentences apart.
    @Test("an app tab line joins the new copy line and the leftovers with one space")
    func anAppTabLineJoinsTheNewCopyLineAndTheLeftovers() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let expected =
            "Saves as a new group, \"Chrome\", used while Chrome is in front. "
            + "3 buttons are not on the bar. Drag one onto a button to swap."
        let line = AppEditWords.line(
            for: .appTab(chrome), appName: "Chrome", copyName: "Chrome", leftoverCount: 3, isLocked: false)
        #expect(line == expected)
    }

    /// Input: an app tab entry for Chrome and one button left off the bar. Expected: the new copy line, one
    /// space, then `1 button is not on the bar. Drag one onto a button to swap.` Why: the join takes the
    /// sentence the leftovers rule gives, so one button reads singular and three read plural.
    @Test("an app tab line joins one leftover in the singular")
    func anAppTabLineJoinsOneLeftoverInTheSingular() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let expected =
            "Saves as a new group, \"Chrome\", used while Chrome is in front. "
            + "1 button is not on the bar. Drag one onto a button to swap."
        let line = AppEditWords.line(
            for: .appTab(chrome), appName: "Chrome", copyName: "Chrome", leftoverCount: 1, isLocked: false)
        #expect(line == expected)
    }

    /// Input: a locked app tab entry for Chrome, with no button left off the bar and with three. Expected: the
    /// locked line alone in both cases. Why: a locked tab offers no swap, so the leftovers sentence would
    /// promise a drag that does nothing.
    @Test("a locked app tab line is the locked line alone with or without leftovers")
    func aLockedAppTabLineIsTheLockedLineAlone() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let expected =
            "All \(GroupLimits.countRange.upperBound) groups are in use. "
            + "Delete a group in Settings to change Chrome's buttons."
        let alone = AppEditWords.line(
            for: .appTab(chrome), appName: "Chrome", copyName: "Chrome", leftoverCount: 0, isLocked: true)
        let withLeftovers = AppEditWords.line(
            for: .appTab(chrome), appName: "Chrome", copyName: "Chrome", leftoverCount: 3, isLocked: true)
        #expect(alone == expected)
        #expect(withLeftovers == expected)
    }

    /// Input: a copy tab entry for Chrome's copy and no button left off the bar. Expected: the own group line
    /// alone. Why: the copy is where the changes go, and with every button on the bar there is nothing else to
    /// say under the tabs.
    @Test("a copy tab line is the own group line alone with no leftovers")
    func aCopyTabLineIsTheOwnGroupLineAloneWithNoLeftovers() throws {
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        let expected = "Chrome's own group is open. Changes are saved there."
        let line = AppEditWords.line(
            for: .copyTab(copy), appName: "Chrome", copyName: "Chrome", leftoverCount: 0, isLocked: false)
        #expect(line == expected)
    }

    /// Input: a copy tab entry for Chrome's copy and three buttons left off the bar. Expected: the own group
    /// line, one space, then the sentence about the three buttons. Why: an open copy can still hold buttons
    /// left off the bar, and the user swaps one onto a button.
    @Test("a copy tab line joins the own group line and the leftovers with one space")
    func aCopyTabLineJoinsTheOwnGroupLineAndTheLeftovers() throws {
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        let expected =
            "Chrome's own group is open. Changes are saved there. "
            + "3 buttons are not on the bar. Drag one onto a button to swap."
        let line = AppEditWords.line(
            for: .copyTab(copy), appName: "Chrome", copyName: "Chrome", leftoverCount: 3, isLocked: false)
        #expect(line == expected)
    }

    /// Input: a copy tab entry with the locked flag true, once with no button left off the bar and once with
    /// three. Expected: the own group line alone and the leftovers line joined to it, both as they are with the
    /// flag false. Why: a copy that exists is never locked, so the flag is no part of a copy's line.
    @Test("a copy tab line ignores the locked flag")
    func aCopyTabLineIgnoresTheLockedFlag() throws {
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        let alone = AppEditWords.line(
            for: .copyTab(copy), appName: "Chrome", copyName: "Chrome", leftoverCount: 0, isLocked: true)
        let joined = AppEditWords.line(
            for: .copyTab(copy), appName: "Chrome", copyName: "Chrome", leftoverCount: 3, isLocked: true)
        let expected =
            "Chrome's own group is open. Changes are saved there. "
            + "3 buttons are not on the bar. Drag one onto a button to swap."
        #expect(alone == "Chrome's own group is open. Changes are saved there.")
        #expect(joined == expected)
    }

    /// Input: a group entry, with the tab locked or not and with zero, one or three buttons left off the bar.
    /// Expected: nil for every one of those six combinations. Why: a group on screen shows no line, since a
    /// group is not a copy of an app and has no app's name to say.
    @Test("a group entry shows no line whatever the lock and the leftovers")
    func aGroupEntryShowsNoLineWhateverTheLockAndTheLeftovers() throws {
        let group = try EditAppTabFixtures.groupID("group-2")
        for locked in [false, true] {
            for count in [0, 1, 3] {
                let line = AppEditWords.line(
                    for: .group(group), appName: "Chrome", copyName: "Chrome", leftoverCount: count,
                    isLocked: locked)
                #expect(line == nil, "a group entry showed a line with \(count) leftovers")
            }
        }
    }

    /// Input: every text of the tests above: the new copy line of Chrome and of every preset, the own group
    /// line, the locked line, the leftovers sentences of one to three buttons, the swap line, the full list
    /// note, and every line `AppEditWords.line(for:...)` gives for an app tab, a copy tab and a group, locked
    /// or not and with leftovers or not. Expected: none of them holds an em-dash. Why: the bar's words are read
    /// out, copied and shown in small type, so no sentence carries a dash of the wrong width.
    @Test("no word Edit Bar shows carries an em-dash")
    func noWordEditBarShowsCarriesAnEmDash() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        let group = try EditAppTabFixtures.groupID("group-2")
        var texts = [
            AppEditWords.newCopy(appName: "Chrome", copyName: "Chrome"),
            AppEditWords.newCopy(appName: "Chrome", copyName: "Chrome 2"),
            AppEditWords.ownGroup(appName: "Chrome"),
            AppEditWords.locked(appName: "Chrome"),
            AppEditWords.swap(with: "Back"),
            AppEditWords.fullList
        ]
        texts += AppPresets.all.map { AppEditWords.newCopy(appName: $0.name, copyName: $0.name) }
        texts += (1...3).compactMap { AppEditWords.leftovers(count: $0) }
        let entries: [AppEditEntry] = [.appTab(chrome), .copyTab(copy), .group(group)]
        for entry in entries {
            for locked in [false, true] {
                for count in [0, 1, 3] {
                    if let line = AppEditWords.line(
                        for: entry, appName: "Chrome", copyName: "Chrome", leftoverCount: count,
                        isLocked: locked
                    ) {
                        texts.append(line)
                    }
                }
            }
        }
        for text in texts {
            #expect(text.contains("\u{2014}") == false, "the text holds an em-dash: \(text)")
        }
    }
}
