import Testing

@testable import TouchbaraCore

/// The one rule of the bar pin for the app in front. `press` decides what a press does: a filled pin does nothing,
/// a pin with no app known does nothing, and any other press pins the view on screen for that app, through the
/// writer. `appName` decides the name the pin's words give the app: the preset's short name when the app has a
/// preset, else the name the running app reports, else its bundle id. `viewName` decides the name they give the view
/// on screen: the app view is named by its buttons, "<Short name> buttons", which is plural, and any other view by its
/// group, which is singular.
@Suite("The bar pin's rule")
struct PinRuleTests {
    /// Chrome, an app with a preset.
    static let chrome = "com.google.Chrome"
    /// Finder, an app with no preset, which is the usual case.
    static let finder = "com.apple.finder"

    /// Input: the main view on screen for Chrome. Expected: `.nothing`. Why: the pin is filled, and a filled pin
    /// does nothing, so the bar keeps its main view and nothing is written.
    @Test("a press on the main view does nothing")
    func aPressOnTheMainViewDoesNothing() throws {
        let main = PrebuiltGroups.functionKeys.id
        #expect(PinRule.press(shown: main, main: main, bundleID: PinRuleTests.chrome) == .nothing)
    }

    /// Input: Media Keys on screen, Function Keys the main view, and Finder in front. Expected: `.pin` of Media Keys
    /// for Finder. Why: a temporary view is pinned for the app in front, and the writer decides what that saves.
    @Test("a press on a temporary view pins it for the app in front")
    func aPressOnATemporaryViewPinsItForTheAppInFront() throws {
        let main = PrebuiltGroups.functionKeys.id
        let shown = PrebuiltGroups.mediaKeys.id
        #expect(
            PinRule.press(shown: shown, main: main, bundleID: PinRuleTests.finder)
                == .pin(shown, bundleID: PinRuleTests.finder))
    }

    /// Input: the app view on screen for Chrome, which is not the main view. Expected: `.pin` of the app view for
    /// Chrome. Why: the app view is a view like any other, so a pin of it is kept for its own app.
    @Test("a press on the app view pins it for its app")
    func aPressOnTheAppViewPinsItForItsApp() throws {
        let main = PrebuiltGroups.functionKeys.id
        #expect(
            PinRule.press(shown: .appView, main: main, bundleID: PinRuleTests.chrome)
                == .pin(.appView, bundleID: PinRuleTests.chrome))
    }

    /// Input: Media Keys on screen, not the main view, and no app known. Expected: `.nothing`. Why: with no app known
    /// the pin is disabled, and it never writes the whole bar's main view in its place.
    @Test("with no app known a press on a temporary view does nothing")
    func withNoAppKnownAPressOnATemporaryViewDoesNothing() throws {
        let main = PrebuiltGroups.functionKeys.id
        #expect(PinRule.press(shown: PrebuiltGroups.mediaKeys.id, main: main, bundleID: nil) == .nothing)
    }

    /// Input: the main view on screen with no app known. Expected: `.nothing`. Why: a filled pin does nothing whether
    /// or not an app is known, so neither case pins anything.
    @Test("with no app known on the main view a press does nothing")
    func withNoAppKnownOnTheMainViewAPressDoesNothing() throws {
        let main = PrebuiltGroups.functionKeys.id
        #expect(PinRule.press(shown: main, main: main, bundleID: nil) == .nothing)
    }

    /// Input: no app known, with Chrome's preset and a running name. Expected: nil. Why: the pin's words name an app
    /// only when there is one, so with no app known the name is nil and the pin is disabled.
    @Test("with no app known the app has no name")
    func withNoAppKnownTheAppHasNoName() throws {
        let preset = AppPresets.preset(for: PinRuleTests.chrome)
        #expect(PinRule.appName(bundleID: nil, preset: preset, runningName: "Google Chrome") == nil)
    }

    /// Input: Chrome with its preset, named "Chrome", and the running name "Google Chrome". Expected: "Chrome". Why:
    /// an app with a preset is named the way its preset names it, as the switch and the buttons do.
    @Test("an app with a preset is named by its preset")
    func anAppWithAPresetIsNamedByItsPreset() throws {
        let preset = AppPresets.preset(for: PinRuleTests.chrome)
        #expect(
            PinRule.appName(bundleID: PinRuleTests.chrome, preset: preset, runningName: "Google Chrome")
                == "Chrome")
    }

    /// Input: Finder with no preset and the running name "Finder". Expected: "Finder". Why: an app with no preset is
    /// named by the running app, since it has no preset to name it.
    @Test("an app with no preset is named by the running app")
    func anAppWithNoPresetIsNamedByTheRunningApp() throws {
        #expect(
            PinRule.appName(bundleID: PinRuleTests.finder, preset: nil, runningName: "Finder") == "Finder")
    }

    /// Input: Finder with no preset and no running name. Expected: the bundle id "com.apple.finder". Why: the pin
    /// still names the app it is for, so it never reads "Pin Media Keys for " with nothing after it.
    @Test("an app that reports no name is named by its bundle id")
    func anAppThatReportsNoNameIsNamedByItsBundleID() throws {
        #expect(
            PinRule.appName(bundleID: PinRuleTests.finder, preset: nil, runningName: nil)
                == PinRuleTests.finder)
    }

    /// Input: Finder with no preset and an empty running name. Expected: the bundle id "com.apple.finder". Why: an
    /// empty name is no name, so the pin falls back to the bundle id as it does for a missing name.
    @Test("an app that reports an empty name is named by its bundle id")
    func anAppThatReportsAnEmptyNameIsNamedByItsBundleID() throws {
        #expect(
            PinRule.appName(bundleID: PinRuleTests.finder, preset: nil, runningName: "")
                == PinRuleTests.finder)
    }

    /// The config's groups in these tests: the two prebuilt groups, Function Keys and Media Keys, in that order.
    static let groups: [BarGroup] = [PrebuiltGroups.functionKeys, PrebuiltGroups.mediaKeys]

    /// Input: the app view on screen for Chrome, whose preset is named "Chrome", with the two prebuilt groups.
    /// Expected: the text "Chrome buttons", which is plural. Why: the pin's words name the app view by its buttons,
    /// so they read "Chrome buttons are pinned for Chrome", while the group switch keeps naming the app "Chrome".
    @Test("the app view is named by its preset's buttons, which is plural")
    func theAppViewIsNamedByItsPresetsButtons() throws {
        let preset = AppPresets.preset(for: PinRuleTests.chrome)
        #expect(
            PinRule.viewName(of: GroupID.appView, in: PinRuleTests.groups, preset: preset)
                == PinViewName(text: "Chrome buttons", isPlural: true))
    }

    /// Input: Media Keys on screen, with Chrome's preset and the two prebuilt groups. Expected: the group's own name,
    /// "Media Keys", which is singular. Why: a group is one view and keeps its own name, so its words read
    /// "Media Keys is pinned for Chrome".
    @Test("a group is named by its own name and is singular")
    func aGroupIsNamedByItsOwnNameAndIsSingular() throws {
        let preset = AppPresets.preset(for: PinRuleTests.chrome)
        #expect(
            PinRule.viewName(of: PrebuiltGroups.mediaKeys.id, in: PinRuleTests.groups, preset: preset)
                == PinViewName(text: "Media Keys", isPlural: false))
    }

    /// Input: a file group with the app view's id, named "Touchbara App View", and no preset, since that group hides
    /// the app view. Expected: the group's own name, singular. Why: the view on screen is that group, so the words
    /// name it as the group it is, and not as buttons.
    @Test("a file group holding the app view's id is named as that group, since it hides the app view")
    func aFileGroupHoldingTheAppViewIDIsNamedAsThatGroup() throws {
        let hiding = BarGroup(id: GroupID.appView, name: "Touchbara App View", items: [])
        #expect(
            PinRule.viewName(of: GroupID.appView, in: [hiding], preset: nil)
                == PinViewName(text: "Touchbara App View", isPlural: false))
    }

    /// Input: the view "gone-view", which no group of the config has, and no groups. Expected: the id's own text,
    /// singular. Why: a view the config no longer holds still names itself, so the words never show nothing.
    @Test("a view id that no group has is named by its own text")
    func aViewIDThatNoGroupHasIsNamedByItsOwnText() throws {
        let gone = try #require(GroupID("gone-view"))
        #expect(
            PinRule.viewName(of: gone, in: [], preset: nil) == PinViewName(text: "gone-view", isPlural: false)
        )
    }
}
