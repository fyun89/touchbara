import Testing

@testable import TouchbaraCore

/// The group id of the prebuilt function-keys group.
private let functionKeys = PrebuiltGroups.functionKeys.id

/// The group id of the prebuilt media-keys group.
private let mediaKeys = PrebuiltGroups.mediaKeys.id

@Suite("The holding-fn pop-up of the Bar block")
struct BarSettingsFnHoldModelTests {
    // Input: three groups (function keys, media keys and the coding group) and no saved choice. Expected: the
    // items are the three groups in config order and then Next group, and function keys is selected. Why: the
    // pop-up lists the groups as the file orders them, with Next group last, and shows the default choice.
    @Test("the items are the groups in config order, then Next group, with Function Keys selected")
    func itemsAreTheGroupsThenNextGroup() throws {
        let coding = try BarViewsFixtures.groupID("coding")
        let document = try BarViewsFixtures.threeGroups()
        let model = BarSettingsModel(document: document, keptChoice: .one)
        let expected: [FnHoldChoice] = [.group(functionKeys), .group(mediaKeys), .group(coding), .nextGroup]
        #expect(model.fnHold.items.map(\.choice) == expected)
        #expect(model.fnHold.selected == .group(functionKeys))
    }

    // Input: the two prebuilt groups and a saved choice of media keys. Expected: the pop-up selects media
    // keys. Why: the pop-up shows the choice the file holds, as the Default Group pop-up shows its saved
    // choice.
    @Test("the pop-up selects the saved choice")
    func selectsTheSavedChoice() {
        let document = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .group(mediaKeys))
        #expect(BarSettingsModel(document: document, keptChoice: .one).fnHold.selected == .group(mediaKeys))
    }

    // Input: the two prebuilt groups and a saved choice of a group the file lacks. Expected: the pop-up
    // selects Function Keys, which holding fn shows then. Why: a choice whose group is gone falls back to
    // Function Keys, as the bar does.
    @Test("a saved choice whose group is gone shows Function Keys")
    func aGoneChoiceShowsFunctionKeys() throws {
        let gone = try BarViewsFixtures.groupID("gone")
        let document = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .group(gone))
        #expect(
            BarSettingsModel(document: document, keptChoice: .one).fnHold.selected == .group(functionKeys))
    }

    // Input: the media keys group alone and a saved choice of a group the file lacks. Expected: the pop-up
    // selects Next group. Why: with the choice gone and no Function Keys, the next-group choice is the
    // fallback.
    @Test("with the choice and Function Keys both gone, the pop-up selects Next group")
    func withFunctionKeysGoneSelectsNextGroup() throws {
        let gone = try BarViewsFixtures.groupID("gone")
        let document = ConfigDocument(groups: [PrebuiltGroups.mediaKeys], fnHold: .group(gone))
        #expect(BarSettingsModel(document: document, keptChoice: .one).fnHold.selected == .nextGroup)
    }

    // Input: the two prebuilt groups and a saved choice that is the app view's id, which no group of the file
    // has. Expected: the pop-up selects Function Keys, the choice that holding fn shows. Why: the app view is
    // no group of the file, so a hand-edited app view id falls back like any missing group, and the pop-up
    // never shows a choice that fn would not use.
    @Test("a saved app view id that no group of the file has shows Function Keys")
    func aStoredAppViewIdShowsFunctionKeys() {
        let document = ConfigDocument(groups: PrebuiltGroups.all, fnHold: .group(GroupID.appView))
        #expect(
            BarSettingsModel(document: document, keptChoice: .one).fnHold.selected == .group(functionKeys))
    }

    // Input: none; the words of the pop-up. Expected: the label is "Holding fn shows", with no colon, and the
    // Next group item is titled "Next group". Why: the words are the pop-up's own, and a test keeps them from
    // drifting.
    @Test("the label has no colon and the Next group item is titled Next group")
    func theWordsAreTheSpecs() {
        #expect(FnHoldPopUp.label == "Holding fn shows")
        #expect(FnHoldPopUp.nextGroupTitle == "Next group")
    }

    // Input: a pop-up that selects a group of the file. Expected: the caption says that holding fn shows this
    // group, and that holding fn changes nothing when the bar is already on it. Why: the caption tells the
    // user what the chosen group does, and a group choice is the first of the two captions.
    @Test("a group choice shows the caption that says holding fn changes nothing on the chosen group")
    func aGroupChoiceShowsItsCaption() {
        let popUp = FnHoldPopUp(groups: [], selected: .group(functionKeys))
        let expected = """
            Holding fn shows this group. If the bar is already on it, holding fn changes nothing.
            """
        #expect(popUp.caption == expected)
    }

    // Input: a pop-up that selects Next group. Expected: the caption says that holding fn shows the next
    // group, as a tap on the group switch does. Why: with the next-group choice the caption matches what the
    // switch does.
    @Test("the next-group choice shows the caption that matches the group switch")
    func theNextGroupChoiceShowsItsCaption() {
        let popUp = FnHoldPopUp(groups: [], selected: .nextGroup)
        let expected = """
            Holding fn shows the next group, as a tap on the group switch does.
            """
        #expect(popUp.caption == expected)
    }
}
