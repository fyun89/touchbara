import Testing

@testable import TouchbaraCore

/// The bundle id of Chrome, the app with a preset that these tests put in front.
private let chromeID = BarViewsFixtures.chromeID

/// The bundle id of Safari, whose pin must never answer for Chrome.
private let safariID = BarViewsFixtures.safariID

/// The group id of the prebuilt function-keys group, the first group of a new file.
private let functionKeys = BarViewsFixtures.functionKeys

/// The group id of the prebuilt media-keys group, the group these tests save as the main view or a pin.
private let mediaKeys = BarViewsFixtures.mediaKeys

/// The main view of `document` with `preset`'s app in front, as `BarViews` reads it: the preset's bundle id, and the
/// preset as the app whose app view may show. A nil `preset` is no app in front.
private func frontMainView(in document: ConfigDocument, front preset: AppPreset?) -> GroupID {
    MainView.resolve(in: document, frontBundleID: preset?.bundleID, app: preset)
}

/// The main view of the bar with the app in front, `frontMainView(in:front:)`. With no app in front the answer is
/// the whole bar's main view, whatever the pins and take-over say. With an app, its own saved choice is read first,
/// for an app with no preset too; then, with a preset, the app view when take-over is on, then the whole bar's main
/// view. A saved choice that names a group the document no longer has, or text that is no id, is skipped and never
/// rewritten.
@Suite("The main view for the app in front")
struct BarViewsMainViewTests {
    /// Input: a plain document of the two prebuilt groups with no main view and no app pins, and no app in
    /// front. Expected: function keys, the first group. Why: with no app in front a new file's main view is
    /// its first group.
    @Test("with no app in front a plain document resolves to its first group")
    func noAppInFrontOnAPlainDocumentResolvesToTheFirstGroup() {
        let answer = frontMainView(in: BarViewsFixtures.twoGroups, front: nil)
        #expect(answer == functionKeys)
    }

    /// Input: the whole bar's main view saved as media keys, Chrome's pin saved as the app view, take-over
    /// on, and no app in front. Expected: media keys. Why: an app pin and take-over only act for an app with
    /// a preset, so with none the whole bar's main view stands.
    @Test("with no app in front the app pin and take-over are ignored")
    func noAppInFrontIgnoresTheAppPinAndTakeOver() {
        let document = BarViewsFixtures.document(
            mainView: mediaKeys, appMainViews: [chromeID: "touchbara-app-view"], takeOver: true)
        #expect(frontMainView(in: document, front: nil) == mediaKeys)
    }

    /// Input: a document of no groups with take-over off and Chrome's pin saved as the app view, and no app
    /// in front. Expected: function keys, the prebuilt fallback. Why: a document with no group has no first
    /// group to fall to, so the answer is the first group the app ships, whatever the pins say.
    @Test("with no app in front a document of no groups falls back to the prebuilt function keys")
    func noAppInFrontWithNoGroupsFallsBackToThePrebuiltGroup() {
        let document = BarViewsFixtures.document(
            groups: [], appMainViews: [chromeID: "touchbara-app-view"], takeOver: false)
        #expect(frontMainView(in: document, front: nil) == functionKeys)
    }

    /// Input: Chrome in front, take-over on, and a plain document with no main view and no app pins.
    /// Expected: the app view. Why: an app with a preset takes over the bar by default, so its own view is
    /// the main view.
    @Test("an app with a preset and take-over on resolves to the app view")
    func aPresetWithTakeOverOnResolvesToTheAppView() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        #expect(frontMainView(in: BarViewsFixtures.twoGroups, front: chrome) == .appView)
    }

    /// Input: Chrome in front, take-over on, and the whole bar's main view saved as media keys with no app
    /// pins. Expected: the app view. Why: the whole bar's main view is what the app view takes over from, so
    /// it does not decide the answer for an app with a preset.
    @Test("an app with a preset and take-over on resolves to the app view whatever the main view is")
    func aPresetWithTakeOverOnIgnoresTheWholeBarMainView() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(mainView: mediaKeys)
        #expect(frontMainView(in: document, front: chrome) == .appView)
    }

    /// Input: Chrome in front, take-over off, no main view and no app pins. Expected: function keys, the
    /// first group. Why: with take-over off the app view is not the main view, so the whole bar's main view,
    /// the first group, stands.
    @Test("an app with a preset and take-over off resolves to the first group")
    func aPresetWithTakeOverOffResolvesToTheFirstGroup() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(takeOver: false)
        #expect(frontMainView(in: document, front: chrome) == functionKeys)
    }

    /// Input: Chrome in front, take-over off, and the whole bar's main view saved as media keys with no app
    /// pins. Expected: media keys. Why: with take-over off the answer falls to the whole bar's main view,
    /// which names a group.
    @Test("an app with a preset and take-over off resolves to the saved main view")
    func aPresetWithTakeOverOffResolvesToTheSavedMainView() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(mainView: mediaKeys, takeOver: false)
        #expect(frontMainView(in: document, front: chrome) == mediaKeys)
    }

    /// Input: Chrome in front, take-over on, Chrome's pin saved as the id of media keys, and the main view
    /// saved as function keys. Expected: media keys. Why: a pin that names a group the document has is the
    /// app's own choice, and it wins over the app view that take-over would show.
    @Test("a pin of an existing group wins over the app view when take-over is on")
    func aPinOfAnExistingGroupWinsWhenTakeOverIsOn() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(
            mainView: functionKeys, appMainViews: [chromeID: "media-keys"], takeOver: true)
        #expect(frontMainView(in: document, front: chrome) == mediaKeys)
    }

    /// Input: the same document as the test above with take-over off. Expected: media keys. Why: a pin of a
    /// group is the app's own choice, so it wins with take-over off too, over the whole bar's main view.
    @Test("a pin of an existing group wins over the main view when take-over is off")
    func aPinOfAnExistingGroupWinsWhenTakeOverIsOff() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(
            mainView: functionKeys, appMainViews: [chromeID: "media-keys"], takeOver: false)
        #expect(frontMainView(in: document, front: chrome) == mediaKeys)
    }

    /// Input: Chrome's pin saved as the app view text, the main view saved as function keys, and take-over
    /// off. Expected: the app view. Why: the pin says the app view, so the app view answers even when
    /// take-over is off.
    @Test("a pin of the app view wins when take-over is off")
    func aPinOfTheAppViewWinsWhenTakeOverIsOff() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(
            mainView: functionKeys, appMainViews: [chromeID: "touchbara-app-view"], takeOver: false)
        #expect(frontMainView(in: document, front: chrome) == .appView)
    }

    /// Input: the same pin of the app view with take-over on, and the main view saved as function keys.
    /// Expected: the app view. Why: the pin and take-over agree here, so the answer is the app view whichever
    /// one is read first.
    @Test("a pin of the app view wins when take-over is on")
    func aPinOfTheAppViewWinsWhenTakeOverIsOn() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(
            mainView: functionKeys, appMainViews: [chromeID: "touchbara-app-view"], takeOver: true)
        #expect(frontMainView(in: document, front: chrome) == .appView)
    }

    /// Input: Chrome's pin saved as "gone", an id of no group in the document, with take-over on. Expected:
    /// the app view, and the document still holds "gone" afterwards. Why: a pin of a removed group is skipped
    /// and never rewritten, so the answer falls to take-over.
    @Test("a pin of a removed group is ignored with take-over on and kept as it was")
    func aPinOfARemovedGroupIsIgnoredWithTakeOverOn() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(appMainViews: [chromeID: "gone"], takeOver: true)
        #expect(frontMainView(in: document, front: chrome) == .appView)
        #expect(document.appMainViews[chromeID] == "gone", "the skipped pin is not rewritten")
    }

    /// Input: Chrome's pin saved as "gone", an id of no group in the document, with take-over off. Expected:
    /// function keys, the whole bar's main view, and the document still holds "gone". Why: a skipped pin
    /// falls to the whole bar's main view, and reading the answer never changes the saved value.
    @Test("a pin of a removed group is ignored with take-over off and kept as it was")
    func aPinOfARemovedGroupIsIgnoredWithTakeOverOff() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(appMainViews: [chromeID: "gone"], takeOver: false)
        #expect(frontMainView(in: document, front: chrome) == functionKeys)
        #expect(document.appMainViews[chromeID] == "gone", "the skipped pin is not rewritten")
    }

    /// Input: Chrome's pin saved as "Not An Id!", text that is no group id at all, with take-over on.
    /// Expected: the app view. Why: text that is no id is skipped the same way as a removed group, so it
    /// never becomes an error.
    @Test("a pin that is no group id is ignored with take-over on")
    func aPinThatIsNoGroupIDIsIgnoredWithTakeOverOn() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(appMainViews: [chromeID: "Not An Id!"], takeOver: true)
        #expect(frontMainView(in: document, front: chrome) == .appView)
    }

    /// Input: Chrome's pin saved as "Not An Id!" with take-over off. Expected: function keys, the whole bar's
    /// main view. Why: a pin that is no id falls to the whole bar's main view exactly as a removed group
    /// does.
    @Test("a pin that is no group id is ignored with take-over off")
    func aPinThatIsNoGroupIDIsIgnoredWithTakeOverOff() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(appMainViews: [chromeID: "Not An Id!"], takeOver: false)
        #expect(frontMainView(in: document, front: chrome) == functionKeys)
    }

    /// Input: Safari's pin saved as media keys, Chrome in front, and take-over on and then off. Expected: the
    /// app view with take-over on and function keys with it off, never media keys. Why: a pin names its own
    /// app alone, so Safari's entry never answers for Chrome.
    @Test("another app's pin never answers for Chrome")
    func anotherAppsPinNeverAnswersForChrome() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let withTakeOver = BarViewsFixtures.document(appMainViews: [safariID: "media-keys"], takeOver: true)
        let withoutTakeOver = BarViewsFixtures.document(
            appMainViews: [safariID: "media-keys"], takeOver: false)
        #expect(frontMainView(in: withTakeOver, front: chrome) == .appView, "take-over shows the app view")
        #expect(
            frontMainView(in: withoutTakeOver, front: chrome) == functionKeys, "not Safari's media keys")
    }

    /// Input: a document of no groups, Chrome in front and take-over on. Expected: the app view. Why: the app
    /// view does not need a group of the document, so take-over shows it even with no group at all.
    @Test("an app with a preset and take-over on resolves to the app view in a document of no groups")
    func aPresetWithTakeOverOnResolvesToTheAppViewWithNoGroups() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(groups: [], takeOver: true)
        #expect(frontMainView(in: document, front: chrome) == .appView)
    }

    /// Input: a document of no groups, Chrome in front and take-over off. Expected: function keys, the
    /// prebuilt fallback. Why: with take-over off and no group the answer is the first group the app ships.
    @Test("an app with a preset and take-over off resolves to the prebuilt function keys with no groups")
    func aPresetWithTakeOverOffResolvesToThePrebuiltGroupWithNoGroups() throws {
        let chrome = try BarViewsFixtures.preset(chromeID)
        let document = BarViewsFixtures.document(groups: [], takeOver: false)
        #expect(frontMainView(in: document, front: chrome) == functionKeys)
    }

    /// Guard: Input: Chrome's saved choice saved as the app view text, with the whole bar's main view saved as
    /// media keys, and Chrome's saved choice saved as media keys, with the main view saved as function keys. Both
    /// are read for Chrome with no app view for it (`app` nil, as when a group hides the app view). Expected: media
    /// keys both times. Why: a saved app view is honoured only for an app with an app view, so here it is skipped
    /// and the whole bar's main view answers, while a saved group choice is honoured for any app.
    @Test("with no app view for the app, its app view choice is skipped and its group choice is honoured")
    func withNoAppViewTheAppViewChoiceIsSkippedAndTheGroupChoiceIsHonoured() {
        let appViewPin = BarViewsFixtures.document(
            mainView: mediaKeys, appMainViews: [chromeID: "touchbara-app-view"])
        #expect(
            MainView.resolve(in: appViewPin, frontBundleID: chromeID, app: nil) == mediaKeys,
            "the app view pin is skipped")
        let groupPin = BarViewsFixtures.document(
            mainView: functionKeys, appMainViews: [chromeID: "media-keys"])
        #expect(
            MainView.resolve(in: groupPin, frontBundleID: chromeID, app: nil) == mediaKeys,
            "the group pin is honoured")
    }
}
