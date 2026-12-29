import Testing

@testable import TouchbaraCore

/// The group id of the prebuilt function-keys group, which is the first group of a new file.
private let functionKeys = PrebuiltGroups.functionKeys.id

/// The group id of the prebuilt media-keys group, the group these tests save as a pin.
private let mediaKeys = PrebuiltGroups.mediaKeys.id

/// The bundle id of the app in front in the tests that pin for one app.
private let appKey = "com.example.chrome"

/// A document of the two prebuilt groups in menu order, which is what a new file holds.
private let prebuiltDocument = ConfigDocument(groups: PrebuiltGroups.all)

/// The same two groups in the other order, media keys first, so the first group of the document is not the
/// function-keys group.
private let reversedDocument = ConfigDocument(
    groups: [PrebuiltGroups.mediaKeys, PrebuiltGroups.functionKeys])

/// The group id of `text`, or a loud failure that names it, so a typo in a test id cannot pass as nil.
private func groupID(_ text: String) throws -> GroupID {
    try #require(GroupID(text), "'\(text)' is not a group id")
}

/// A third group: the prebuilt media-keys group with the fields of a prebuilt group and a new id and name,
/// since a config may hold up to sixteen groups (`GroupLimits.countRange`).
private func thirdGroup() throws -> BarGroup {
    BarGroup(
        id: try groupID("coding"), name: "Coding", symbol: PrebuiltGroups.mediaKeys.symbol,
        items: PrebuiltGroups.mediaKeys.items)
}

/// A document of three groups: function keys, media keys and the third group, in that order.
private func threeGroups() throws -> ConfigDocument {
    ConfigDocument(groups: PrebuiltGroups.all + [try thirdGroup()])
}

/// `document` with `bar.mainView` saved as `view`, as the pin button does for the whole bar.
private func withMainView(_ document: ConfigDocument, _ view: GroupID) -> ConfigDocument {
    var copy = document
    copy.mainView = view
    return copy
}

/// `document` with the pin of the app `key` saved as the text `view`, as the pin button does for one app.
/// The text is what the file holds, so a test can save text that names no group of the document.
private func withAppMainView(
    _ document: ConfigDocument, _ key: String, _ view: String
) -> ConfigDocument {
    var copy = document
    copy.appMainViews[key] = view
    return copy
}

/// The main view is the group the bar returns to after a temporary view, and the user sets it with the pin
/// button. The file saves the bar's main view in `bar.mainView` and the view of one app in
/// `bar.appMainViews`. `MainView.resolve` reads those two fields and answers with one group of the
/// document: the pin of the app in front when there is one, then the saved main view, then the first group
/// of the document. A saved id that names a group the document no longer has is skipped, never an error and
/// never rewritten.
@Suite("The main view")
struct MainViewTests {
    /// Input: a document of the two groups with media keys first, no `bar.mainView` and no app key.
    /// Expected: media keys, the first group of the document. Why: an absent `mainView` means "the first
    /// group", which follows the order of the list and not the order of the prebuilt groups.
    @Test("a document with no main view resolves to its first group")
    func aDocumentWithNoMainViewResolvesToItsFirstGroup() throws {
        let document = reversedDocument
        #expect(document.mainView == nil, "the file names no main view")
        #expect(MainView.resolve(in: document) == PrebuiltGroups.mediaKeys.id)
    }

    /// Input: `bar.mainView` saved as media keys, once in the prebuilt order and once with the groups in
    /// the other order. Expected: media keys both times. Why: the saved id names the group itself, so a pin
    /// survives a later reorder of the groups.
    @Test("a saved main view names its group whatever the order of the groups")
    func aSavedMainViewNamesItsGroupWhateverTheOrder() throws {
        #expect(prebuiltDocument.groups.map(\.id) == [functionKeys, mediaKeys], "the prebuilt order")
        let saved = withMainView(prebuiltDocument, mediaKeys)
        #expect(MainView.resolve(in: saved) == mediaKeys)
        let turned = withMainView(reversedDocument, mediaKeys)
        #expect(turned.groups.map(\.id) == [mediaKeys, functionKeys], "the other order")
        #expect(MainView.resolve(in: turned) == mediaKeys, "the pin survived the reorder")
    }

    /// Input: `bar.mainView` saved as `gone`, which the document has no group for. Expected: the first
    /// group of the document, and the document exactly as it was. Why: a saved id of a group that left the
    /// list is skipped, never an error, and reading never rewrites the file's value.
    @Test("a saved main view of a group the config has no longer is skipped")
    func aSavedMainViewOfAGoneGroupIsSkipped() throws {
        let gone = try groupID("gone")
        let document = withMainView(reversedDocument, gone)
        let before = document
        #expect(MainView.resolve(in: document) == PrebuiltGroups.mediaKeys.id)
        #expect(document == before, "resolve reads only and never rewrites a saved id")
        #expect(document.mainView == gone, "the skipped id is still what the file saved")
    }

    /// Input: three groups, `bar.mainView` saved as media keys and the pin of `appKey` saved as the third
    /// group, resolved once with that app key and once with none. Expected: the third group for the app and
    /// media keys for no app. Why: the pin of the app in front is the first match and the whole bar's main
    /// view is the second.
    @Test("the pin of one app wins over the main view")
    func thePinOfOneAppWinsOverTheMainView() throws {
        let third = try thirdGroup()
        let three = try threeGroups()
        let document = withAppMainView(withMainView(three, mediaKeys), appKey, third.id.rawValue)
        #expect(document.appMainViews[appKey] == third.id.rawValue, "the app pin is saved")
        #expect(MainView.resolve(in: document, frontBundleID: appKey, app: nil) == third.id)
        #expect(MainView.resolve(in: document) == mediaKeys, "with no app the main view stands")
    }

    /// Input: a document with `bar.mainView` saved as media keys and four app entries: one with no entry in
    /// `appMainViews`, one whose entry is the text "app", one whose entry is the id "gone", and one
    /// document with no main view whose entry is the id "gone". Expected: media keys for the first three and
    /// the first group for the last. Why: an entry that names no group of the document is skipped, so the
    /// answer falls to the main view and then to the first group.
    @Test("an app pin that names no group of the config falls to the main view")
    func anAppPinThatNamesNoGroupFallsToTheMainView() throws {
        let withMain = withMainView(prebuiltDocument, mediaKeys)
        let noEntry = withMain
        let plainText = withAppMainView(withMain, appKey, "app")
        let unknownID = withAppMainView(withMain, appKey, "gone")
        #expect(noEntry.appMainViews.isEmpty, "the app has no entry at all")
        #expect(
            MainView.resolve(in: noEntry, frontBundleID: appKey, app: nil) == mediaKeys, "no entry of the app"
        )
        #expect(
            MainView.resolve(in: plainText, frontBundleID: appKey, app: nil) == mediaKeys,
            "no group has 'app'")
        #expect(
            MainView.resolve(in: unknownID, frontBundleID: appKey, app: nil) == mediaKeys,
            "no group has 'gone'")
        let noMainView = withAppMainView(prebuiltDocument, appKey, "gone")
        #expect(noMainView.mainView == nil, "no main view and no group for the app pin")
        #expect(
            MainView.resolve(in: noMainView, frontBundleID: appKey, app: nil)
                == PrebuiltGroups.functionKeys.id)
    }

    /// Input: three groups, `bar.mainView` saved as function keys and the pin of `appKey` saved as media
    /// keys, resolved with no app key and with an app that has no entry. Expected: function keys both
    /// times. Why: with no app in front, `appMainViews` is not read at all, and an app with no entry of its
    /// own takes the main view.
    @Test("a nil app key ignores the app pins")
    func aNilAppKeyIgnoresTheAppPins() throws {
        let three = try threeGroups()
        let document = withAppMainView(withMainView(three, functionKeys), appKey, mediaKeys.rawValue)
        #expect(document.appMainViews[appKey] == mediaKeys.rawValue, "the file pins media keys for the app")
        #expect(MainView.resolve(in: document) == functionKeys, "with no app key the main view stands")
        #expect(
            MainView.resolve(in: document, frontBundleID: "com.example.none", app: nil) == functionKeys,
            "an app with no entry takes the main view")
    }

    /// Input: a document with no groups at all, no main view, no app pins, resolved with and without an app
    /// key. Expected: `PrebuiltGroups.functionKeys.id` both times. Why: a document with no group has no
    /// first group to fall to, so the answer is the first group the app ships.
    @Test("a document with no groups falls back to the prebuilt function keys")
    func aDocumentWithNoGroupsFallsBackToThePrebuiltGroup() throws {
        let empty = ConfigDocument(groups: [])
        #expect(empty.groups.isEmpty, "the document has no group at all")
        #expect(MainView.resolve(in: empty) == PrebuiltGroups.functionKeys.id)
        #expect(
            MainView.resolve(in: empty, frontBundleID: appKey, app: nil) == PrebuiltGroups.functionKeys.id)
    }
}
