import Foundation
import Testing

@testable import TouchbaraCore

/// The bundle id of Chrome, an app with a preset: its normal view is its app view while take-over is on.
private let chromeID = BarViewsFixtures.chromeID

/// The bundle id of Finder, an app with no preset, so its normal view is the bar's main view.
private let finderID = BarViewsFixtures.finderID

/// The group id of the prebuilt media-keys group, a view that differs from the normal one in most cases below.
private let mediaKeys = BarViewsFixtures.mediaKeys

/// The group id of the prebuilt function-keys group, the first group of a new file.
private let functionKeys = BarViewsFixtures.functionKeys

/// The one rule for an app's choice of view, which the bar's pin and the Settings rows share. A view other than the
/// app's normal view is saved for the app, the normal view deletes the entry that is there, and the normal view with no
/// entry leaves the document alone. The normal view is the app view for an app with a preset while take-over is on,
/// and the bar's main view otherwise. Each test is one case of the rule, or one fact the rule depends on.
@Suite("The rule that decides save, delete or leave for an app's choice")
struct AppChoiceRuleTests {
    /// Input: take-over on, Chrome with no entry, and the view media keys. Expected: `.save(mediaKeys)`. Why: a view
    /// that is not the app's normal view is the app's own choice, so it is saved for that app.
    @Test("a view other than the normal one is saved for the app")
    func aViewOtherThanTheNormalOneIsSaved() {
        let document = BarViewsFixtures.document()
        #expect(AppChoiceRule.operation(for: mediaKeys, bundleID: chromeID, in: document) == .save(mediaKeys))
    }

    /// Input: take-over on, Chrome with the app view saved, which equals its normal view, and the view media keys.
    /// Expected: `.save(mediaKeys)`. Why: the entry is replaced with another
    /// view, so a view other than the normal one replaces an entry that equals the normal view too.
    @Test("a view other than the normal one replaces an entry that equals the normal view")
    func aViewOtherThanTheNormalOneReplacesAnEntryThatEqualsIt() {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: GroupID.appView.rawValue])
        #expect(AppChoiceRule.operation(for: mediaKeys, bundleID: chromeID, in: document) == .save(mediaKeys))
    }

    /// Input: take-over on, Chrome with no entry, and the view of its app view, which is its normal view. Expected:
    /// `.leave`. Why: a pin of the normal view with no entry to remove has nothing to change, so the document stays.
    @Test("the normal view with no entry leaves the document alone")
    func theNormalViewWithNoEntryLeavesTheDocumentAlone() {
        let document = BarViewsFixtures.document()
        #expect(AppChoiceRule.operation(for: .appView, bundleID: chromeID, in: document) == .leave)
    }

    /// Input: take-over on, Chrome with media keys saved, and the normal view of its app view. Expected: `.delete`.
    /// Why: pinning the normal view removes the entry, so the app shows its normal view again.
    @Test("the normal view deletes an entry that differs from it")
    func theNormalViewDeletesAnEntryThatDiffers() {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: mediaKeys.rawValue])
        #expect(AppChoiceRule.operation(for: .appView, bundleID: chromeID, in: document) == .delete)
    }

    /// Input: take-over on, Chrome with the app view saved as its entry, and the normal view of its app view. Expected:
    /// `.delete`. Why: a Settings row picked back to normal, or removed,
    /// deletes the entry. The bar's own pin never asks this question, see the view test below.
    @Test("the normal view deletes an entry that already equals it")
    func theNormalViewDeletesAnEntryThatAlreadyEqualsIt() {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: GroupID.appView.rawValue])
        #expect(AppChoiceRule.operation(for: .appView, bundleID: chromeID, in: document) == .delete)
    }

    /// Input: take-over off, Chrome with no entry, and the app view and then the first group. Expected: the app view is
    /// `.save(.appView)` and the first group, which is the normal view now, is `.leave`. Why: with take-over off the app
    /// view is an ordinary view of the app, and the normal view of the app is the bar's main view.
    @Test("with take-over off the app view is an ordinary save and the first group is normal")
    func withTakeOverOffTheAppViewIsAnOrdinarySave() {
        let document = BarViewsFixtures.document(takeOver: false)
        #expect(AppChoiceRule.operation(for: .appView, bundleID: chromeID, in: document) == .save(.appView))
        #expect(AppChoiceRule.operation(for: functionKeys, bundleID: chromeID, in: document) == .leave)
    }

    /// Input: take-over off, Chrome with media keys saved, and the first group, which is its normal view. Expected:
    /// `.delete`. Why: the normal view with an entry deletes it whatever take-over is set to.
    @Test("with take-over off the normal group deletes the entry")
    func withTakeOverOffTheNormalGroupDeletesTheEntry() {
        let document = BarViewsFixtures.document(
            appMainViews: [chromeID: mediaKeys.rawValue], takeOver: false)
        #expect(AppChoiceRule.operation(for: functionKeys, bundleID: chromeID, in: document) == .delete)
    }

    /// Input: the bar's main view on media keys, Finder with no preset and no entry, and then Finder with function keys
    /// saved. Expected: media keys is `.leave` and function keys is `.save`, then media keys is `.delete`. Why: an app with
    /// no preset has the bar's main view as its normal view, so it is the same rule with that view as the normal one.
    @Test("an app with no preset has the bar's main view as its normal view")
    func anAppWithNoPresetHasTheBarsMainViewAsItsNormalView() {
        let plain = BarViewsFixtures.document(mainView: mediaKeys)
        #expect(AppChoiceRule.operation(for: mediaKeys, bundleID: finderID, in: plain) == .leave)
        #expect(
            AppChoiceRule.operation(for: functionKeys, bundleID: finderID, in: plain) == .save(functionKeys))
        let saved = BarViewsFixtures.document(
            mainView: mediaKeys, appMainViews: [finderID: functionKeys.rawValue])
        #expect(AppChoiceRule.operation(for: mediaKeys, bundleID: finderID, in: saved) == .delete)
    }

    /// Input: the documents with take-over on and off, Chrome and Finder. Expected: the normal view of Chrome is its app
    /// view with take-over on and the first group with it off, and the normal view of Finder is the first group either
    /// way. Why: the normal view is the one place the app's default is read, and the rule above depends on it.
    @Test("the normal view is the app view only for an app with a preset while take-over is on")
    func theNormalViewIsTheAppViewOnlyForAnAppWithAPresetAndTakeOverOn() {
        let on = BarViewsFixtures.document()
        let off = BarViewsFixtures.document(takeOver: false)
        #expect(AppChoiceRule.normalView(for: chromeID, in: on) == .appView)
        #expect(AppChoiceRule.normalView(for: chromeID, in: off) == functionKeys)
        #expect(AppChoiceRule.normalView(for: finderID, in: on) == functionKeys)
    }

    /// Input: a document with a group that has the app view's id, which hides the app view, and Chrome with no entry.
    /// Expected: the normal view of Chrome is the first group, and the first group is `.leave`. Why: a group with the app
    /// view's id hides the app view for every app, so the bar shows the main view for Chrome too.
    @Test("a group that hides the app view makes the bar's main view the normal view of the app")
    func aGroupThatHidesTheAppViewMakesTheMainViewNormal() {
        let hiding = BarGroup(
            id: GroupID.appView, name: "Hidden", symbol: PrebuiltGroups.mediaKeys.symbol, items: [])
        let document = ConfigDocument(groups: [PrebuiltGroups.functionKeys, hiding])
        #expect(AppChoiceRule.normalView(for: chromeID, in: document) == functionKeys)
        #expect(AppChoiceRule.operation(for: functionKeys, bundleID: chromeID, in: document) == .leave)
    }

    /// Input: take-over on, Chrome with the app view saved as its entry, and the bar read for Chrome in front. Expected:
    /// the bar's main view is the normal view, which is the same view the pin would press. Why: when the saved choice is
    /// the normal view, the pin is on and the bar asks the writer nothing.
    @Test("an entry equal to the normal view makes the bar's view the normal one, so the pin asks nothing")
    func anEntryEqualToTheNormalViewMakesThePinOn() {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: GroupID.appView.rawValue])
        let bar = BarViews(document: document, frontBundleID: chromeID)
        #expect(bar.main == AppChoiceRule.normalView(for: chromeID, in: document))
    }

    /// Input: take-over on, Chrome with an entry that names a group the document lacks, the bar read for Chrome in front,
    /// and the two views the rule can get. Expected: the bar's main view is the normal view, a pin of the normal view
    /// leaves the document alone, and a pin of another view saves it. Why: a stale entry is no choice, so it never shows,
    /// and a pin of the normal view then asks nothing, while a pin of any other view saves it.
    @Test("a stale entry is read as no choice, so the bar shows the normal view and the rule leaves it")
    func aStaleEntryIsReadAsNoChoice() {
        let document = BarViewsFixtures.document(appMainViews: [chromeID: "ghost-group"])
        let bar = BarViews(document: document, frontBundleID: chromeID)
        #expect(bar.main == .appView)
        #expect(AppChoiceRule.operation(for: .appView, bundleID: chromeID, in: document) == .leave)
        #expect(AppChoiceRule.operation(for: mediaKeys, bundleID: chromeID, in: document) == .save(mediaKeys))
    }
}
