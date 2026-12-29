import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The look of an edit overlay that Core decides: whether a bar button of the shown group shows its resize
/// grip, whether the shown group is a locked app tab, and the name a swap line gives a button. Every item and
/// width comes from the presets and the fixtures, never typed in, except the two grid units an icon alone
/// takes, which `WidthUnits` gives.
@Suite("The look of the edit overlays of a bar")
struct EditOverlayLookTests {
    /// The id of the copy of Chrome these tests build, a valid group id.
    private static let copyID = "chrome-copy"

    /// The narrowest width a copy of `preset` is drawn compact at: the width the compact row of its own items
    /// needs, which that row fits exactly (the same width `AppCopyTests` reads).
    private func compactWidth(of preset: AppPreset) -> CGFloat {
        AppViewFit.rowWidth(
            of: AppViewFit.row(of: preset.items, keptTitles: preset.keptTitles, width: 0).items)
    }

    /// The width the full row of `preset` needs, which a copy of it is drawn whole at.
    private func fullWidth(of preset: AppPreset) -> CGFloat {
        AppViewFit.rowWidth(of: preset.items)
    }

    /// A session on a copy of `preset` that stores `items`, drawn at `width`, with the copy shown.
    private func copySession(of preset: AppPreset, items: [BarItem], width: CGFloat) throws -> EditSession {
        let copy = BarGroup(
            id: try EditAppTabFixtures.groupID(Self.copyID), name: preset.name, items: items,
            app: preset.bundleID)
        let config = ConfigDocument(barHeight: 40, groups: [copy], unused: [])
        return try #require(
            EditSession(config: config, layer: try EditAppTabFixtures.groupID(Self.copyID), barWidth: width))
    }

    /// The copy group the session shows, read from its draft, so a test can ask the bar's own rule how it draws it.
    private func shownGroup(of session: EditSession) throws -> BarGroup {
        try #require(session.resultingConfig.groups.first { $0.id == session.layer })
    }

    /// True when the item is a spacer, the one kind a compact row leaves alone.
    private func isSpacer(_ item: BarItem) -> Bool {
        if case .spacer = item.kind {
            return true
        }
        return false
    }

    /// Input: an ordinary group of two buttons with no title, the first one shown, on a bar of the test width.
    /// Expected: the first button shows its grip, an id the group does not hold shows none, and the group is not
    /// locked. Why: an ordinary group is drawn as it is stored, so its buttons keep the grip they had before.
    @Test("a button of an ordinary group shows its grip, and an id the group does not hold shows none")
    func aPlainGroupButtonShowsItsGrip() throws {
        let config = try EditAppTabFixtures.plainConfig(groups: 2)
        let session = try #require(
            EditSession(
                config: config, layer: try EditAppTabFixtures.groupID("group-1"),
                barWidth: EditAppTabFixtures.width))
        let first = try EditAppTabFixtures.firstItemID(session)
        #expect(session.showsResizeGrip(barItemID: first))
        #expect(!session.showsResizeGrip(barItemID: "no-such-button"))
        #expect(!session.isShownGroupLocked)
    }

    /// Input: Chrome's app tab over as many plain groups as the list holds, so the copy is unchanged and every
    /// other group is in use. Expected: the tab is locked, and none of its buttons shows a grip. Why: a locked
    /// tab's buttons do not drag, and a resize is a drag Core refuses, so a grip there would do nothing.
    @Test("a locked app tab shows no grip on any of its buttons")
    func aLockedTabShowsNoGrip() throws {
        let locked = try EditAppTabFixtures.plainTab(groups: GroupLimits.countRange.upperBound)
        #expect(locked.isShownGroupLocked)
        #expect(!locked.items.isEmpty, "the copy holds buttons, so the loop below tests something")
        for item in locked.items {
            #expect(!locked.showsResizeGrip(barItemID: item.id), "\(item.id) is on a locked tab")
        }
    }

    /// Input: a copy of Chrome drawn at the width its full row needs. Expected: the copy is not compact, the copy is
    /// not locked, and every button shows its grip. Why: a copy whose row is whole draws each button at the width it
    /// stores, so each resize shows on the bar.
    @Test("a copy drawn whole shows a grip on every button")
    func aWholeCopyShowsEveryGrip() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let session = try copySession(of: chrome, items: chrome.items, width: fullWidth(of: chrome))
        let group = try shownGroup(of: session)
        #expect(
            !AppCopy.drawn(of: group, width: fullWidth(of: chrome)).isCompact, "the full row fits its width")
        #expect(!session.isShownGroupLocked)
        for item in session.items {
            #expect(session.showsResizeGrip(barItemID: item.id), "\(item.id) draws its stored width")
        }
    }

    /// Input: each app's copy drawn at the width its compact row needs, so each button that is not kept, has an icon
    /// and is not a spacer is drawn as its icon alone. Expected: those buttons show no grip, while a kept button (one
    /// that types a word), a spacer and a button with no icon keep theirs. Why: an icon alone is the same width
    /// whatever the button stores, so a grip there would resize nothing on the bar, while the other buttons still
    /// draw the width they store.
    @Test("in a compact copy the icon-only buttons show no grip, and kept buttons and spacers keep theirs")
    func aCompactCopyShowsGripsOnlyWhereTheWidthShows() throws {
        // The three kinds are read from the shipped presets, so the checks below cannot pass by testing nothing.
        #expect(
            AppPresets.all.contains { !$0.keptTitles.isEmpty }, "an app types a word, so a kept button exists"
        )
        #expect(AppPresets.all.contains { $0.items.contains { isSpacer($0) } }, "an app has a spacer")
        #expect(
            AppPresets.all.contains { preset in
                preset.items.contains {
                    !preset.keptTitles.contains($0.id) && $0.hasIconSource && !isSpacer($0)
                }
            }, "an app has a button the compact row draws as its icon alone")
        for preset in AppPresets.all {
            let narrow = compactWidth(of: preset)
            let session = try copySession(of: preset, items: preset.items, width: narrow)
            let group = try shownGroup(of: session)
            #expect(
                AppCopy.drawn(of: group, width: narrow).isCompact,
                "\(preset.name) is compact at its narrowest width")
            for item in preset.items {
                let iconAlone = !preset.keptTitles.contains(item.id) && item.hasIconSource && !isSpacer(item)
                #expect(
                    session.showsResizeGrip(barItemID: item.id) == !iconAlone,
                    "\(preset.name): \(item.id) in the compact copy")
            }
        }
    }

    /// Input: Chrome's copy drawn at its compact width, where one button that is not kept and has an icon is stored
    /// already as its icon alone at the compact width, and the same copy drawn whole. Expected: the button shows no
    /// grip while the row is compact, and shows one when the row is whole. Why: a comparison of the stored button with
    /// its drawn form would miss this button, since the two are equal; the compact row decides, so the grip stays off
    /// where a width change would not show.
    @Test("a button stored at the compact form shows no grip while the row is compact")
    func aButtonStoredAtTheCompactFormShowsNoGrip() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let target = try #require(
            chrome.items.first { !chrome.keptTitles.contains($0.id) && $0.hasIconSource && !isSpacer($0) })
        let stored = chrome.items.map { item in
            item.id == target.id
                ? item.copy(title: "", explicitWidth: .fixed(WidthUnits.width(units: 2))) : item
        }
        let narrow = try copySession(of: chrome, items: stored, width: compactWidth(of: chrome))
        #expect(
            !narrow.showsResizeGrip(barItemID: target.id),
            "the compact row blanks it, so its width shows nothing")
        let whole = try copySession(of: chrome, items: stored, width: fullWidth(of: chrome))
        #expect(whole.showsResizeGrip(barItemID: target.id), "the whole row draws its stored width")
    }

    /// Input: a plain group whose first button has the title "Reload" and whose second has no title and no preset
    /// help, and Chrome's copy, whose "Prev Tab" button has a title and whose back button has only a preset help.
    /// Expected: a button with a title is named by it, a button with no title is named by its preset help, and a
    /// button with neither has no name. Why: the swap line names the button a tile would replace, by its title, or
    /// else by the help the bar gives it.
    @Test("a swap line names a button by its title, then by its help, and a bare button has no name")
    func aButtonIsNamedByItsTitleThenItsHelp() throws {
        let titled = BarItem(
            id: "titled", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Reload",
            width: .fixed(WidthUnits.width(units: 3)))
        let bare = BarItem(
            id: "bare", kind: .button(.keystroke(keyCode: 0, modifiers: [])),
            width: .fixed(WidthUnits.width(units: 3)))
        let plain = BarGroup(
            id: try EditAppTabFixtures.groupID("plain"), name: "Plain", items: [titled, bare])
        let plainSession = try #require(
            EditSession(
                config: ConfigDocument(barHeight: 40, groups: [plain], unused: []),
                layer: try EditAppTabFixtures.groupID("plain"), barWidth: EditAppTabFixtures.width))
        #expect(plainSession.buttonName(ofItem: "titled") == "Reload")
        #expect(plainSession.buttonName(ofItem: "bare") == nil, "no title and no preset help leave no name")

        let chrome = try EditAppTabFixtures.chrome()
        let session = try copySession(of: chrome, items: chrome.items, width: EditAppTabFixtures.width)
        let withTitle = try #require(chrome.buttons.first { !$0.item.title.isEmpty && !$0.help.isEmpty })
        #expect(session.buttonName(ofItem: withTitle.item.id) == withTitle.item.title, "the title names it")
        let withoutTitle = try #require(chrome.buttons.first { $0.item.title.isEmpty && !$0.help.isEmpty })
        #expect(session.buttonName(ofItem: withoutTitle.item.id) == withoutTitle.help, "the help names it")
    }

    /// Input: an id that no button of the shown copy holds. Expected: no name. Why: a swap line for an id the draft
    /// does not hold has no button to name, so the line falls back to "this button" rather than a stale name.
    @Test("an id the shown copy does not hold has no name")
    func anUnknownIDHasNoName() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let session = try copySession(of: chrome, items: chrome.items, width: EditAppTabFixtures.width)
        #expect(session.buttonName(ofItem: "no-such-button") == nil, "no button of the copy has that id")
    }
}
