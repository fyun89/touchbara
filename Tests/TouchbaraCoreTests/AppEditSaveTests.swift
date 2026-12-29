import Testing

@testable import TouchbaraCore

/// What an Edit Bar save writes and pins for the app's copy. A user save writes the
/// draft, is refused when the copy cannot fit, and pins the app to the copy. A signal save writes what fits and pins
/// nothing. The entry Edit Bar opened decides the pin. Every session here is built from the presets and the edit
/// fixtures, never from typed items.
@Suite("Edit Bar save: the document, the refusal and the pin of the app's copy")
struct AppEditSaveTests {
    /// Chrome's app tab over the fixture groups, with the first button of its copy removed, so the copy is changed.
    private static func changedTab() throws -> EditSession {
        var session = try EditAppTabFixtures.chromeTab()
        _ = session.remove(try EditAppTabFixtures.firstItemID(session))
        return session
    }

    /// The pin that makes Chrome's app point at `view`, as `ConfigOwner.AppPin` carries it to the owner.
    private static func chromePin(view: GroupID) -> ConfigOwner.AppPin {
        ConfigOwner.AppPin(bundleID: EditAppTabFixtures.chromeBundleID, view: view)
    }

    // Input: Chrome's copy with its first button removed, so the copy is changed, saved by a Done. Expected: the
    // document is the draft, which holds the copy. Why: a changed copy is written, so a Done takes it to the file.
    @Test("a Done writes the draft with the changed copy in it")
    func doneWritesTheChangedCopy() throws {
        let session = try Self.changedTab()
        #expect(session.isAppTabChanged)
        let document = AppEditSave.document(of: session, isSignal: false)
        #expect(document == session.documentToSave)
        #expect(document.groups.contains { $0.id == session.appTabID })
    }

    // Input: the same changed copy, which no view, pin or switch button names, saved on a signal. Expected: the
    // document is the signal document, which leaves the copy out. Why: a signal save cannot wait for an answer, and
    // it writes no copy that nothing uses.
    @Test("a signal save leaves out a changed copy that nothing names")
    func signalLeavesOutAChangedUnnamedCopy() throws {
        let session = try Self.changedTab()
        let document = AppEditSave.document(of: session, isSignal: true)
        #expect(document == session.documentForSignalSave)
        #expect(!document.groups.contains { $0.id == session.appTabID })
    }

    /// A session of one plain group more than the group limit allows, shown on its first group. A locked app tab takes
    /// no change, so the Edit Bar cannot reach this count from its own tabs; the refusal guards it all the same.
    private static func overTheGroupLimit() throws -> EditSession {
        let config = try EditAppTabFixtures.plainConfig(groups: GroupLimits.countRange.upperBound + 1)
        return try #require(
            EditSession(
                config: config, layer: try EditAppTabFixtures.groupID("group-1"),
                barWidth: EditAppTabFixtures.width))
    }

    // Input: a session that would write one group more than the limit, saved by a Done. Expected: the save is
    // refused as too many groups. Why: the file holds at most the group limit, so the save is refused and the
    // session stays open.
    @Test("a Done that would write more groups than the limit is refused as too many groups")
    func doneOverTheGroupLimitIsRefused() throws {
        let session = try Self.overTheGroupLimit()
        #expect(AppEditSave.refusal(of: session, isSignal: false) == .tooManyGroups)
    }

    // Input: the same session over the limit, saved on a signal. Expected: no refusal. Why: a signal save cannot be
    // refused, so it writes what fits (`documentForSignalSave`).
    @Test("a signal save is never refused, even over the group limit")
    func signalSaveIsNeverRefused() throws {
        let session = try Self.overTheGroupLimit()
        #expect(AppEditSave.refusal(of: session, isSignal: true) == nil)
    }

    // Input: Chrome's copy unchanged, on a Done. Expected: no pin. Why: an unchanged copy is not written, so Chrome is
    // not pinned to it, and a Done with nothing changed writes nothing.
    @Test("an unchanged app tab pins nothing")
    func unchangedAppTabPinsNothing() throws {
        let session = try EditAppTabFixtures.chromeTab()
        let pin = AppEditSave.pin(
            for: .appTab(try EditAppTabFixtures.chrome()), in: session, document: session.documentToSave,
            isSignal: false)
        #expect(pin == nil)
    }

    // Input: Chrome's app tab with its copy changed, on a Done. Expected: the pin that points Chrome at the copy.
    // Why: a changed copy is saved, and a Done pins its app to the copy.
    @Test("a changed app tab pins Chrome to its copy")
    func changedAppTabPinsChromeToItsCopy() throws {
        let session = try Self.changedTab()
        let copy = try #require(session.appTabID)
        let pin = AppEditSave.pin(
            for: .appTab(try EditAppTabFixtures.chrome()), in: session, document: session.documentToSave,
            isSignal: false)
        #expect(pin == Self.chromePin(view: copy))
    }

    // Input: the changed app tab on a signal. Expected: no pin. Why: a signal save pins nothing.
    @Test("a signal save pins nothing, even for a changed copy")
    func signalSavePinsNothing() throws {
        let session = try Self.changedTab()
        let pin = AppEditSave.pin(
            for: .appTab(try EditAppTabFixtures.chrome()), in: session,
            document: AppEditSave.document(of: session, isSignal: true), isSignal: true)
        #expect(pin == nil)
    }

    // Input: a changed app tab whose document leaves the copy out, as a signal's document does, on a user Done.
    // Expected: no pin. Why: the copy's pin is never written beside a document that dropped the changed copy.
    @Test("a pin is never written beside a document that dropped the changed copy")
    func noPinBesideADocumentThatDroppedTheCopy() throws {
        let session = try Self.changedTab()
        let pin = AppEditSave.pin(
            for: .appTab(try EditAppTabFixtures.chrome()), in: session, document: session.withoutAppTab,
            isSignal: false)
        #expect(pin == nil)
    }

    // Input: an existing copy of Chrome opened as its own group, saved by a Done with no change. Expected: the pin
    // that points Chrome at the copy again. Why: a Done on a copy's own tab pins the copy and shows it.
    @Test("a Done on an existing copy pins its app to the copy, even with no change")
    func copyTabPinsItsAppWithNoChange() throws {
        let copyID = try EditAppTabFixtures.groupID("chrome-copy")
        let fitted = AppCopy.fittedItems(of: try EditAppTabFixtures.chrome(), width: EditAppTabFixtures.width)
        let copy = BarGroup(
            id: copyID, name: "Chrome", items: fitted, app: EditAppTabFixtures.chromeBundleID)
        let config = ConfigDocument(barHeight: 40, groups: [copy], unused: [])
        let session = try #require(
            EditSession(config: config, layer: copyID, barWidth: EditAppTabFixtures.width))
        let pin = AppEditSave.pin(
            for: .copyTab(copyID), in: session, document: session.documentToSave, isSignal: false)
        #expect(pin == Self.chromePin(view: copyID))
    }

    // Input: an existing copy opened as its own group, saved by a Done, where the document no longer holds the copy.
    // Expected: no pin. Why: a pin to a group the file does not hold would name nothing.
    @Test("a copy's tab pins nothing when the document no longer holds the copy")
    func copyTabPinsNothingWhenTheCopyIsGone() throws {
        let copyID = try EditAppTabFixtures.groupID("chrome-copy")
        let fitted = AppCopy.fittedItems(of: try EditAppTabFixtures.chrome(), width: EditAppTabFixtures.width)
        let copy = BarGroup(id: copyID, name: "Chrome", items: fitted, app: EditAppTabFixtures.chromeBundleID)
        let config = ConfigDocument(barHeight: 40, groups: [copy], unused: [])
        let session = try #require(
            EditSession(config: config, layer: copyID, barWidth: EditAppTabFixtures.width))
        let pin = AppEditSave.pin(
            for: .copyTab(copyID), in: session, document: try EditAppTabFixtures.plainConfig(groups: 1),
            isSignal: false)
        #expect(pin == nil)
    }

    // Input: an existing copy opened as its own group, saved on a signal. Expected: no pin. Why: a signal save pins
    // nothing, whatever the entry was.
    @Test("a copy's tab on a signal pins nothing")
    func copyTabOnASignalPinsNothing() throws {
        let copyID = try EditAppTabFixtures.groupID("chrome-copy")
        let fitted = AppCopy.fittedItems(of: try EditAppTabFixtures.chrome(), width: EditAppTabFixtures.width)
        let copy = BarGroup(id: copyID, name: "Chrome", items: fitted, app: EditAppTabFixtures.chromeBundleID)
        let config = ConfigDocument(barHeight: 40, groups: [copy], unused: [])
        let session = try #require(
            EditSession(config: config, layer: copyID, barWidth: EditAppTabFixtures.width))
        let pin = AppEditSave.pin(
            for: .copyTab(copyID), in: session, document: session.documentToSave, isSignal: true)
        #expect(pin == nil)
    }

    // Input: a plain group opened by Edit Bar, saved by a Done. Expected: no pin. Why: Edit Bar pins an app only to
    // a copy, never to a group that is not one.
    @Test("a plain group pins nothing")
    func plainGroupPinsNothing() throws {
        let session = try EditAppTabFixtures.plainTab(groups: 2)
        let group = try EditAppTabFixtures.groupID("group-1")
        let pin = AppEditSave.pin(
            for: .group(group), in: session, document: session.documentToSave, isSignal: false)
        #expect(pin == nil)
    }

    // Input: the changed app tab's draft, and the same draft without the copy. Expected: the draft writes the copy
    // as the app tab, and the draft without it does not. Why: the bar takes the tab over only when the file holds it.
    @Test("the app tab counts as written only when the document holds its copy")
    func appTabWrittenFollowsTheCopyInTheDocument() throws {
        let session = try Self.changedTab()
        #expect(AppEditSave.writesAppTab(of: session, document: session.documentToSave))
        #expect(!AppEditSave.writesAppTab(of: session, document: session.withoutAppTab))
    }
}
