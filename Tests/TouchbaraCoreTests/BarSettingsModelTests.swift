import Testing

@testable import TouchbaraCore

/// A config with the prebuilt groups and the given return settings, and every other field as the defaults have it.
private func document(seconds: Int = 10, clicks: ReturnClicks = .two) -> ConfigDocument {
    ConfigDocument(groups: PrebuiltGroups.all, returnSeconds: seconds, returnClicks: clicks)
}

/// The Bar block of the General tab reads its pop-ups from `BarSettingsModel`, and each pop-up writes its choice back
/// through `BarSettingsModel.policy`. These tests check what the model shows for each saved setting, and that a choice
/// maps to the policy and back without loss.
@Suite("The Bar block's model of the return settings and the main view")
struct BarSettingsModelTests {
    /// Input: the three click choices. Expected: they are one, two and timer only, in that order, and each one writes
    /// its own `bar.returnClicks` setting: one, two and timer. Why: the pop-up lists them in this order, and a choice
    /// that wrote another setting would change what the bar does.
    @Test("each click choice writes its own clicks setting, in the pop-up's order")
    func eachClickChoiceWritesItsOwnSetting() {
        #expect(ReturnClickChoice.allCases == [.one, .two, .timerOnly], "the order of the pop-up")
        #expect(ReturnClickChoice.one.clicks == .one)
        #expect(ReturnClickChoice.two.clicks == .two)
        #expect(ReturnClickChoice.timerOnly.clicks == .timer)
    }

    /// Input: the three click choices. Expected: their words are "or after 1 click", "or after 2 clicks" and "on the
    /// timer only". Why: these are the words the pop-up shows, as they are.
    @Test("each click choice reads in the words the pop-up shows")
    func eachClickChoiceReadsInTheWordsOfTheSpec() {
        #expect(ReturnClickChoice.one.title == "or after 1 click")
        #expect(ReturnClickChoice.two.title == "or after 2 clicks")
        #expect(ReturnClickChoice.timerOnly.title == "on the timer only")
    }

    /// Input: the timer values 5, 7, 10, 30 and 60 seconds, and no timer (nil). Expected: "after 5 seconds" and so on
    /// for each value, and "never" for nil. Why: these are the words of the timer pop-up, as it shows them.
    @Test("each timer value reads as after N seconds, and no timer reads as never")
    func eachTimerValueReadsInWords() {
        let titles = [
            5: "after 5 seconds",
            7: "after 7 seconds",
            10: "after 10 seconds",
            30: "after 30 seconds",
            60: "after 60 seconds"
        ]
        for (seconds, title) in titles {
            #expect(BarSettingsModel.title(forSeconds: seconds) == title, Comment(rawValue: "\(seconds)"))
        }
        #expect(BarSettingsModel.title(forSeconds: nil) == "never")
    }

    /// Input: a config with the timer at 30 seconds and the timer-only clicks, and the kept choice one. Expected: the
    /// model shows 30 seconds, the timer-only choice, and the clicks enabled. Why: a timer that is saved reads back as
    /// it is saved, and the kept choice is not used while the clicks are on.
    @Test("a saved timer and click setting read back as they are saved")
    func aSavedTimerAndClickSettingReadBackAsSaved() {
        let model = BarSettingsModel(document: document(seconds: 30, clicks: .timer), keptChoice: .one)
        #expect(model.seconds == 30)
        #expect(model.clickChoice == .timerOnly)
        #expect(model.clicksEnabled)
    }

    /// Input: a config saved as never (clicks off) with 30 seconds kept in the file, and the kept choice two. Expected:
    /// the timer reads as nil, and the clicks show the kept choice two, disabled. Why: never stores the clicks as off,
    /// so the dimmed clicks value is the one the app kept for this run.
    @Test("never reads as no timer, with the kept click choice shown dimmed")
    func neverReadsAsNoTimerWithTheKeptChoiceDimmed() {
        let model = BarSettingsModel(document: document(seconds: 30, clicks: .off), keptChoice: .two)
        #expect(model.seconds == nil)
        #expect(model.clickChoice == .two)
        #expect(model.clicksEnabled == false)
    }

    /// Input: a config saved as never, read after a relaunch, so the kept choice is the default one. Expected: the
    /// clicks show one click, disabled. Why: the choice of never is not saved, so a relaunch shows the default.
    @Test("after a relaunch, never shows the default one click")
    func afterARelaunchNeverShowsOneClick() {
        let model = BarSettingsModel(document: document(clicks: .off), keptChoice: .one)
        #expect(model.clickChoice == .one)
        #expect(model.clicksEnabled == false)
    }

    /// Input: a config with two clicks saved, and the kept choice timer only. Expected: the model shows two clicks,
    /// enabled. Why: the kept choice is for never alone, so a click setting that is on is what the file says.
    @Test("a click setting that is on wins over the kept choice")
    func aClickSettingThatIsOnWinsOverTheKeptChoice() {
        let model = BarSettingsModel(document: document(clicks: .two), keptChoice: .timerOnly)
        #expect(model.clickChoice == .two)
        #expect(model.clicksEnabled)
    }

    /// Input: each click choice saved as its setting, with 10 seconds. Expected: the model reads each choice back, and
    /// the policy written from that model is the choice's own clicks with the 10 seconds. Why: a choice maps to the
    /// policy and back without loss, or a pop-up press would change the other pop-up.
    @Test("each click choice maps to the policy and back")
    func eachClickChoiceMapsToThePolicyAndBack() {
        for choice in ReturnClickChoice.allCases {
            let saved = document(seconds: 10, clicks: choice.clicks)
            let model = BarSettingsModel(document: saved, keptChoice: .one)
            #expect(model.clickChoice == choice, Comment(rawValue: "\(choice)"))
            let policy = BarSettingsModel.policy(
                seconds: model.seconds, choice: model.clickChoice, current: saved.returnSeconds)
            #expect(
                policy == ReturnPolicy(seconds: 10, clicks: choice.clicks), Comment(rawValue: "\(choice)"))
        }
    }

    /// Input: a timer value saved with one click. Expected: the model reads the timer back, and the policy written from
    /// that model is the same timer with one click. Why: the timer pop-up maps to the policy and back without loss.
    @Test("each timer value maps to the policy and back", arguments: [5, 7, 10, 30, 60])
    func eachTimerValueMapsToThePolicyAndBack(seconds: Int) {
        let saved = document(seconds: seconds, clicks: .one)
        let model = BarSettingsModel(document: saved, keptChoice: .one)
        #expect(model.seconds == seconds)
        let policy = BarSettingsModel.policy(
            seconds: model.seconds, choice: model.clickChoice, current: saved.returnSeconds)
        #expect(policy == ReturnPolicy(seconds: seconds, clicks: .one))
    }

    /// Input: never (no timer), with the current timer at 30 seconds and the clicks choice two. Expected: the policy
    /// keeps 30 seconds and turns the clicks off, so the bar stops returning on its own. Why: never stores no timer,
    /// but the seconds the file held stay for when the user leaves never, and the clicks are off while never is on.
    @Test("never keeps the current seconds and turns the clicks off")
    func neverKeepsTheCurrentSecondsAndTurnsTheClicksOff() {
        let policy = BarSettingsModel.policy(seconds: nil, choice: .two, current: 30)
        #expect(policy == ReturnPolicy(seconds: 30, clicks: .off))
        #expect(policy.returnsAutomatically == false)
    }

    /// Input: a timer of 7 seconds with the timer-only choice, and a current timer of 60 seconds that the press
    /// replaces. Expected: the policy is 7 seconds with the timer clicks. Why: a timer the user picks is the one saved,
    /// and the current seconds matter only when the user picks never.
    @Test("a timer the user picks replaces the current seconds")
    func aTimerThePickReplacesTheCurrentSeconds() {
        let policy = BarSettingsModel.policy(seconds: 7, choice: .timerOnly, current: 60)
        #expect(policy == ReturnPolicy(seconds: 7, clicks: .timer))
    }

    /// Input: a never config with the kept choice two, and then the user picks a timer of 10 seconds with the choice
    /// the model shows, which is two, dimmed. Expected: the policy is 10 seconds with two clicks. Why: the clicks
    /// choice comes back when the user leaves never.
    @Test("leaving never restores the kept click choice")
    func leavingNeverRestoresTheKeptClickChoice() {
        let model = BarSettingsModel(document: document(seconds: 30, clicks: .off), keptChoice: .two)
        let policy = BarSettingsModel.policy(seconds: 10, choice: model.clickChoice, current: 30)
        #expect(policy == ReturnPolicy(seconds: 10, clicks: .two))
    }

    /// Input: a config whose saved main view is the media keys group, which the config holds. Expected: the model's
    /// main view is that group. Why: a saved main view that the config still holds is the view the bar returns to.
    @Test("a saved main view that the config holds is the main view")
    func aSavedMainViewThatTheConfigHoldsIsTheMainView() {
        var saved = document()
        saved.mainView = PrebuiltGroups.mediaKeys.id
        #expect(BarSettingsModel(document: saved, keptChoice: .one).mainView == PrebuiltGroups.mediaKeys.id)
    }

    /// Input: a config whose saved main view names a group the config does not hold, and a config with no saved main
    /// view. Expected: the model's main view is the first group in config order in both cases. Why: the main view
    /// falls back to the first group when the saved one is gone, as `MainView.resolve` does.
    @Test("the main view falls back to the first group when the saved one is gone")
    func theMainViewFallsBackToTheFirstGroup() throws {
        let gone = try #require(GroupID("gone-group"), "'gone-group' is not a group id")
        let first = try #require(document().groups.first?.id, "the prebuilt groups have a first group")
        var removed = document()
        removed.mainView = gone
        #expect(BarSettingsModel(document: removed, keptChoice: .one).mainView == first)
        #expect(BarSettingsModel(document: document(), keptChoice: .one).mainView == first)
    }

    /// Input: a config whose groups are in the order media keys, the hand-made group, function keys. Expected: the
    /// model lists the groups in that same order, and it holds no app view. Why: the pop-up lists the groups in config
    /// order, and an app view belongs to its app, so it is never one of the choices.
    @Test("the groups are listed in config order and no app view is listed")
    func theGroupsAreListedInConfigOrderWithNoAppView() throws {
        let handmade = try #require(GroupID("handmade"), "'handmade' is not a group id")
        var reordered = document()
        let handmadeGroup = BarGroup(id: handmade, name: "Hand Made", symbol: "wrench", items: [])
        reordered.groups = [PrebuiltGroups.mediaKeys, handmadeGroup, PrebuiltGroups.functionKeys]
        let model = BarSettingsModel(document: reordered, keptChoice: .one)
        #expect(model.groups == reordered.groups, "the groups are in config order")
        #expect(model.groups.contains { $0.id == GroupID.appView } == false, "no app view is listed")
    }
}
