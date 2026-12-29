import Testing

@testable import TouchbaraCore

/// Chrome and Safari, the apps the draft tests name. Both have a preset, so with
/// take-over on their normal view is the app view.
private let chromeID = BarViewsFixtures.chromeID
private let safariID = BarViewsFixtures.safariID
/// The bundle id of Finder, an app with no preset and no saved choice, so it has no row.
private let finderID = BarViewsFixtures.finderID
private let functionKeys = BarViewsFixtures.functionKeys
private let mediaKeys = BarViewsFixtures.mediaKeys

/// The list model of `document`, built as the list builds it. No app is installed in
/// these tests and no own bundle id is given, so every saved choice is a row.
private func listModel(_ document: ConfigDocument) -> AppChoicesModel {
    AppChoicesModel(document: document, ownBundleID: nil, installedApp: { _ in nil })
}

/// The document of the prebuilt groups and the coding group, with `appMainViews` as its saved choices.
private func documentWithCoding(_ appMainViews: [String: String]) throws -> ConfigDocument {
    let coding = try BarViewsFixtures.codingGroup()
    return BarViewsFixtures.document(groups: PrebuiltGroups.all + [coding], appMainViews: appMainViews)
}

/// The coding group marked for Safari, which Chrome may not pick, since its marked app is Safari.
private func codingMarkedForSafari() throws -> BarGroup {
    let coding = try BarViewsFixtures.codingGroup()
    return BarGroup(
        id: coding.id, name: coding.name, symbol: coding.symbol, items: coding.items, app: safariID)
}

/// The held changes of the apps list: the picks and removals made since the last save. The list
/// shows them, and Save writes them through `AppChoiceWriter`. Nothing here reads or writes a file.
@Suite("The held changes of the apps list")
struct AppChoicesDraftTests {
    /// Input: Chrome and Safari each have media keys saved, and nothing is held. Then Chrome is
    /// picked for function keys, and Safari is removed. Expected: no line while nothing is held,
    /// then "1 change not saved", then "2 changes not saved". Why: the line counts the held changes,
    /// in one set of words for one and for many.
    @Test("the line counts the held changes: none, then one, then two")
    func theLineCountsTheHeldChanges() {
        let document = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue, safariID: mediaKeys.rawValue])
        var draft = AppChoicesDraft(model: listModel(document))
        #expect(draft.notSavedWords == nil)
        draft.pick(functionKeys, for: chromeID)
        #expect(draft.notSavedWords == "1 change not saved")
        draft.remove(safariID)
        #expect(draft.notSavedWords == "2 changes not saved")
    }

    /// Input: Chrome's saved choice is media keys, and Chrome is picked for function keys, which is
    /// held. Then Chrome is picked for media keys again. Expected: the first pick is the change to
    /// write, and the second pick clears it, so no change is held and no line shows. Why: a pick of
    /// the saved choice is no change, so the list does not count it.
    @Test("picking the saved choice again clears the held pick")
    func pickingTheSavedChoiceAgainClearsIt() {
        var draft = AppChoicesDraft(
            model: listModel(BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])))
        draft.pick(functionKeys, for: chromeID)
        #expect(draft.changes == [AppChoiceChange(bundleID: chromeID, view: functionKeys)])
        draft.pick(mediaKeys, for: chromeID)
        #expect(draft.changeCount == 0)
        #expect(draft.changes.isEmpty)
        #expect(draft.notSavedWords == nil)
    }

    /// Input: Chrome's saved choice is media keys, with take-over on, so its normal view is the app
    /// view. One draft picks the app view for Chrome, and another removes Chrome. Expected: the two
    /// drafts are equal, the row is removed and shows the app view, and the change holds no view,
    /// which means the removal. Why: a pick of the normal view is the list's minus, so the row is
    /// dimmed and Save deletes the app's choice.
    @Test("picking the normal view is the same as removing the app's choice")
    func pickingTheNormalViewIsTheSameAsRemoving() throws {
        let saved = AppChoicesDraft(
            model: listModel(BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])))
        var picked = saved
        var removed = saved
        picked.pick(GroupID.appView, for: chromeID)
        removed.remove(chromeID)
        #expect(picked == removed)
        let row = try #require(picked.rows.first)
        #expect(row.isRemoved)
        #expect(row.shownChoice == GroupID.appView)
        #expect(picked.changes == [AppChoiceChange(bundleID: chromeID, view: nil)])
    }

    /// Input: Chrome and Safari each have a saved choice, and both are removed in the list. Then
    /// Chrome is restored. Expected: only Safari stays held, Chrome's row shows its saved media keys
    /// and is no longer removed, and one change is not saved. Why: a restore brings back one row
    /// without touching the others.
    @Test("restoring one removed row leaves the others held")
    func restoringOneRemovedRowLeavesTheOthersHeld() throws {
        let document = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue, safariID: mediaKeys.rawValue])
        var draft = AppChoicesDraft(model: listModel(document))
        draft.remove(chromeID)
        draft.remove(safariID)
        draft.restore(chromeID)
        #expect(draft.changes == [AppChoiceChange(bundleID: safariID, view: nil)])
        let chrome = try #require(draft.rows.first { $0.row.bundleID == chromeID })
        #expect(chrome.held == nil)
        #expect(chrome.shownChoice == mediaKeys)
        #expect(draft.notSavedWords == "1 change not saved")
    }

    /// Input: Chrome is picked for function keys and Safari is removed, both held. Then Cancel drops
    /// every change. Expected: the draft is equal to the one that held nothing, and no line shows.
    /// Why: Cancel leaves the list as the file has it.
    @Test("cancel drops every held change")
    func cancelDropsEveryHeldChange() {
        let document = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue, safariID: functionKeys.rawValue])
        let saved = AppChoicesDraft(model: listModel(document))
        var draft = saved
        draft.pick(functionKeys, for: chromeID)
        draft.remove(safariID)
        draft.cancelAll()
        #expect(draft == saved)
        #expect(draft.notSavedWords == nil)
    }

    /// Input: Chrome is picked for function keys and held. Then the file changes from outside: Safari
    /// is pinned for function keys, and then Chrome's entry is taken away. Expected: Chrome's pick
    /// stays held after the pin, and after the unpin it still shows and is still the change to
    /// write, on the row it last showed. Safari's row shows its new saved choice. Why: a held row
    /// keeps its value while the file changes around it, and Save writes that value.
    @Test("a held pick survives an outside pin and an outside unpin of its app")
    func aHeldPickSurvivesAnOutsidePinAndUnpin() throws {
        let start = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue, safariID: mediaKeys.rawValue])
        var draft = AppChoicesDraft(model: listModel(start))
        draft.pick(functionKeys, for: chromeID)
        let outsidePin = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue, safariID: functionKeys.rawValue])
        draft.rebase(onto: listModel(outsidePin))
        #expect(draft.changes == [AppChoiceChange(bundleID: chromeID, view: functionKeys)])
        let safari = try #require(draft.rows.first { $0.row.bundleID == safariID })
        #expect(safari.held == nil)
        #expect(safari.shownChoice == functionKeys)
        let outsideUnpin = BarViewsFixtures.document(appMainViews: [safariID: functionKeys.rawValue])
        draft.rebase(onto: listModel(outsideUnpin))
        #expect(draft.changes == [AppChoiceChange(bundleID: chromeID, view: functionKeys)])
        let chrome = try #require(draft.rows.first { $0.row.bundleID == chromeID })
        #expect(chrome.held == .view(functionKeys))
        #expect(draft.notSavedWords == "1 change not saved")
    }

    /// Input: Chrome has media keys saved and the coding group exists, and the list removes Chrome, so the
    /// removal is held. Then the file unpins Chrome from outside: the coding group stays and Chrome's
    /// entry is gone. Expected: after the rebase Chrome's row is still shown with the removal held, and
    /// the change to write is still the removal of Chrome's choice. Why: a held row keeps the held value
    /// while the file changes around it, and Save writes it, so the row and its count line do not vanish
    /// when the entry is already gone from the file.
    @Test("a held removal stays when its app left the file")
    func aHeldRemovalStaysWhenItsAppLeavesTheFile() throws {
        let saved = try documentWithCoding([chromeID: mediaKeys.rawValue])
        var draft = AppChoicesDraft(model: listModel(saved))
        draft.remove(chromeID)
        #expect(draft.changes == [AppChoiceChange(bundleID: chromeID, view: nil)])
        let unpinned = try documentWithCoding([:])
        draft.rebase(onto: listModel(unpinned))
        let chrome = try #require(draft.rows.first { $0.row.bundleID == chromeID })
        #expect(chrome.held == .normal)
        #expect(draft.changes == [AppChoiceChange(bundleID: chromeID, view: nil)])
    }

    /// Input: the coding group is picked for Chrome, which holds it, and then the file deletes the
    /// coding group. Expected: the held pick is dropped, Chrome's row shows its saved media keys, and
    /// nothing is held. Why: a pick of a group the file no longer has is no change to write.
    @Test("a held pick of a group the file deleted is dropped")
    func aHeldPickOfADeletedGroupIsDropped() throws {
        let saved = try documentWithCoding([chromeID: mediaKeys.rawValue])
        let codingID = try BarViewsFixtures.groupID("coding")
        var draft = AppChoicesDraft(model: listModel(saved))
        draft.pick(codingID, for: chromeID)
        #expect(draft.changeCount == 1)
        let deleted = BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])
        draft.rebase(onto: listModel(deleted))
        #expect(draft.changeCount == 0)
        #expect(draft.rows.first?.shownChoice == mediaKeys)
    }

    /// Input: Chrome and Safari each have media keys, and the coding group exists. The list picks the coding
    /// group for Chrome and removes Safari, so both are held. Then the file unpins Chrome and deletes the
    /// coding group, and the draft is rebased on that file. Expected: Chrome's departed pick is dropped, so
    /// Chrome has no row and only Safari's removal is held, and Save writes that removal alone and reports
    /// `.written`. Why: a pick of a group the file no longer has is no change to write, so it must not make
    /// Save refuse the whole batch.
    @Test("a held pick of a deleted group drops when its app left the file, and Save writes the rest")
    func aDepartedRowsPickOfADeletedGroupIsDroppedAndSaveWritesTheRest() throws {
        let saved = try documentWithCoding([chromeID: mediaKeys.rawValue, safariID: mediaKeys.rawValue])
        let codingID = try BarViewsFixtures.groupID("coding")
        var draft = AppChoicesDraft(model: listModel(saved))
        draft.pick(codingID, for: chromeID)
        draft.remove(safariID)
        #expect(draft.changeCount == 2)
        let latest = BarViewsFixtures.document(appMainViews: [safariID: mediaKeys.rawValue])
        draft.rebase(onto: listModel(latest))
        #expect(draft.changes == [AppChoiceChange(bundleID: safariID, view: nil)])
        #expect(draft.rows.allSatisfy { $0.row.bundleID != chromeID })
        let bytes = try latest.encoded()
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let report = AppChoiceWriter.apply(changes: draft.changes, owner: owner)
        #expect(report.outcome == .written)
        #expect(report.operations == [safariID: .delete])
        #expect(owner.document.appMainViews.isEmpty)
        #expect(files.writes.count == 1)
    }

    /// Input: Chrome has media keys with take-over off, so its normal view is the main view, the function
    /// keys. Chrome is picked for the app view, which is not its normal view, so the pick is held. Then the
    /// file unpins Chrome and its row leaves. Expected: the pick of the app view stays held on the row it
    /// last showed, and it is still the change to write. Why: the app view is no group of the file, so a
    /// rebase must not drop it for lack of a group.
    @Test("a held pick of the app view stays when its app left the file")
    func aHeldPickOfTheAppViewStaysWhenItsAppLeaves() throws {
        let start = BarViewsFixtures.document(
            mainView: functionKeys, appMainViews: [chromeID: mediaKeys.rawValue], takeOver: false)
        var draft = AppChoicesDraft(model: listModel(start))
        draft.pick(GroupID.appView, for: chromeID)
        #expect(draft.changes == [AppChoiceChange(bundleID: chromeID, view: GroupID.appView)])
        draft.rebase(onto: listModel(BarViewsFixtures.document(mainView: functionKeys, takeOver: false)))
        let chrome = try #require(draft.rows.first { $0.row.bundleID == chromeID })
        #expect(chrome.held == .view(GroupID.appView))
        #expect(draft.changes == [AppChoiceChange(bundleID: chromeID, view: GroupID.appView)])
    }

    /// Input: the coding group is picked for Chrome while it is an ordinary group. Then the file marks
    /// it for Safari, so Chrome may no longer pick it. Expected: the held pick is dropped on the
    /// rebase, and a pick of that group from the rebased list holds nothing, since the list greys it.
    /// Why: a group marked for another app is refused for Chrome, so its pick is no change to write.
    @Test("a held pick the group rule now refuses is dropped, and a new pick of it holds nothing")
    func aHeldPickTheGroupRuleRefusesIsDropped() throws {
        let codingID = try BarViewsFixtures.groupID("coding")
        let saved = try documentWithCoding([chromeID: mediaKeys.rawValue])
        var draft = AppChoicesDraft(model: listModel(saved))
        draft.pick(codingID, for: chromeID)
        let markedCoding = try codingMarkedForSafari()
        let marked = BarViewsFixtures.document(
            groups: PrebuiltGroups.all + [markedCoding], appMainViews: [chromeID: mediaKeys.rawValue])
        draft.rebase(onto: listModel(marked))
        #expect(draft.changeCount == 0)
        draft.pick(codingID, for: chromeID)
        #expect(draft.changeCount == 0)
    }

    /// Input: Chrome is picked for function keys and held, and the save comes back refused by the
    /// owner. Expected: the draft is equal to what it was before the save, and the line shows the same
    /// count. Why: a refused save keeps the changes held, so the notice can be read and the save retried.
    @Test("a refused save keeps every change held")
    func aRefusedSaveKeepsEveryChangeHeld() {
        var draft = AppChoicesDraft(
            model: listModel(BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])))
        draft.pick(functionKeys, for: chromeID)
        let before = draft
        draft.finish(.refused(message: "The config would break a rule."))
        #expect(draft == before)
        #expect(draft.notSavedWords == "1 change not saved")
    }

    /// Input: two changes held, Chrome picked for function keys and Safari removed. Then the save
    /// ends with each of two answers that reach the file or the run, in turn: the file is written,
    /// and the change is held in memory for the run. Expected: after each answer nothing is held and
    /// no line shows. Why: a change that reached the file or the run is no longer a change to save,
    /// and the list is rebuilt from the running config.
    @Test("a save that wrote the file or held the change in memory clears the held changes")
    func aSaveThatWroteOrHeldClearsTheChanges() {
        let document = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue, safariID: mediaKeys.rawValue])
        var written = AppChoicesDraft(model: listModel(document))
        written.pick(functionKeys, for: chromeID)
        written.remove(safariID)
        written.finish(.written)
        #expect(written.changeCount == 0)
        #expect(written.notSavedWords == nil)
        var held = AppChoicesDraft(model: listModel(document))
        held.pick(functionKeys, for: chromeID)
        held.remove(safariID)
        held.finish(.heldInMemory(.fileHasWarnings))
        #expect(held.changeCount == 0)
        #expect(held.notSavedWords == nil)
    }

    /// Input: Chrome has its saved choice with take-over on. Expected: its row carries the app view as
    /// its normal view. Why: the list needs the normal view to tell a pick of it, which is a removal,
    /// from a pick of a group, and the pop-up marks the same view as normal.
    @Test("a row carries its normal view, which is the app view while take-over is on")
    func aRowCarriesItsNormalView() throws {
        let model = listModel(BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue]))
        let row = try #require(model.rows.first)
        #expect(row.normalView == GroupID.appView)
    }

    /// Input: Chrome has a saved choice and Finder has none, so Finder has no row. Then Finder is
    /// picked for function keys and removed. Expected: nothing is held. Why: the list holds changes
    /// only for the rows it shows.
    @Test("a pick or a removal for an app with no row holds nothing")
    func aChangeForAnAppWithNoRowHoldsNothing() {
        var draft = AppChoicesDraft(
            model: listModel(BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])))
        draft.pick(functionKeys, for: finderID)
        draft.remove(finderID)
        #expect(draft.changeCount == 0)
    }
}
