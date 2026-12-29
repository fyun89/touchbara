import Testing

@testable import TouchbaraCore

/// The pin button shows and says one thing: `PinLook`. `viewName` is the name of the view on screen, `isOn`
/// is true when that view is the main view, and `appName` is the short name of the app in front when the pin
/// is for that app. The tooltip names the view and the app, the accessibility label is "Pin", and the
/// accessibility value says whether the pin is on. With no app known the pin is disabled.
@Suite("The pin button's words")
struct PinLookTests {
    /// One case the words are checked in: the name of the view on screen, whether that view is the main
    /// view, and the app the pin is for when there is one.
    struct Case: CustomStringConvertible, Sendable {
        /// The name of the view on screen.
        let viewName: String
        /// Whether the view on screen is the main view.
        let isOn: Bool
        /// The short name of the app in front when the pin is for that app, and nil when no app is known.
        let appName: String?

        /// The case as text, so a failing expectation names the case it failed on.
        var description: String {
            "on \(isOn), app \(appName ?? "none")"
        }
    }

    /// The four cases: the view on screen pinned and not pinned, with an app in front and with none.
    static let cases: [Case] = [
        Case(viewName: "Function Keys", isOn: true, appName: nil),
        Case(viewName: "Function Keys", isOn: false, appName: nil),
        Case(viewName: "Function Keys", isOn: true, appName: "Chrome"),
        Case(viewName: "Function Keys", isOn: false, appName: "Chrome")
    ]

    /// Input: the view on screen named "Function Keys" and pinned as the main view, with no app known. Expected:
    /// the tooltip "Set the Default Group in Settings > General.", the label "Pin", the value "on" and `isOn` true.
    /// Why: with no app known the pin is disabled, since a press could only pin the view for the whole bar, which
    /// the pin never does. Its hover says where the Default Group is set instead.
    @Test("on with no app the button is disabled and says where the Default Group is set")
    func onWithNoAppTheButtonSaysWhereTheDefaultGroupIsSet() throws {
        let look = PinLook(viewName: "Function Keys", isOn: true)
        #expect(look.tooltip == "Set the Default Group in Settings > General.")
        #expect(look.accessibilityLabel == "Pin")
        #expect(look.accessibilityValue == "on")
        #expect(look.isOn == true)
    }

    /// Input: the view on screen named "Function Keys" and not the main view, with no app known. Expected: the
    /// tooltip "Set the Default Group in Settings > General.", the value "off" and `isOn` false. Why: with no app
    /// known the pin is disabled whatever the view is, and the value still says the pin is off.
    @Test("off with no app the button is disabled and says where the Default Group is set")
    func offWithNoAppTheButtonSaysWhereTheDefaultGroupIsSet() throws {
        let look = PinLook(viewName: "Function Keys", isOn: false)
        #expect(look.tooltip == "Set the Default Group in Settings > General.")
        #expect(look.accessibilityLabel == "Pin")
        #expect(look.accessibilityValue == "off")
        #expect(look.isOn == false)
    }

    /// Input: the view on screen named "Function Keys", pinned, and the app in front named "Chrome".
    /// Expected: the tooltip "Function Keys is pinned for Chrome". Why: a pin of one app names both the view and
    /// the app it belongs to, so the words never claim the whole bar.
    @Test("on with an app the button says the view is pinned for that app")
    func onWithAnAppTheButtonNamesTheApp() throws {
        let look = PinLook(viewName: "Function Keys", isOn: true, appName: "Chrome")
        #expect(look.tooltip == "Function Keys is pinned for Chrome")
        #expect(look.accessibilityLabel == "Pin")
        #expect(look.accessibilityValue == "on")
    }

    /// Input: the view on screen named "Function Keys", not the main view, and the app in front named "Chrome".
    /// Expected: the tooltip "Pin Function Keys for Chrome". Why: an unpinned view of one app offers the pin for
    /// that app only.
    @Test("off with an app the button offers to pin the view for that app")
    func offWithAnAppTheButtonOffersToPinTheViewForThatApp() throws {
        let look = PinLook(viewName: "Function Keys", isOn: false, appName: "Chrome")
        #expect(look.tooltip == "Pin Function Keys for Chrome")
        #expect(look.accessibilityValue == "off")
        #expect(look.accessibilityLabel == "Pin")
    }

    /// Input: each of the four cases in `cases`, with its view name, pin state and app. Expected: the accessibility
    /// label is "Pin" every time, and `isOn` is the state of the case. Why: the label names the button and not the
    /// view, so it stays the same whatever the view, the pin and the app are.
    @Test("the accessibility label is Pin in all four cases", arguments: PinLookTests.cases)
    func theAccessibilityLabelIsPinInAllFourCases(_ look: Case) throws {
        let words = PinLook(viewName: look.viewName, isOn: look.isOn, appName: look.appName)
        #expect(words.accessibilityLabel == "Pin", "\(look)")
        #expect(words.isOn == look.isOn, "\(look)")
    }

    /// Input: each of the four cases in `cases`. Expected: `isEnabled` is true exactly when an app is known, that is
    /// when the case names one. Why: a press pins the view for the app in front, so with no app there is nothing to
    /// pin and the pin is disabled.
    @Test("the pin is enabled exactly when an app is known", arguments: PinLookTests.cases)
    func thePinIsEnabledExactlyWhenAnAppIsKnown(_ look: Case) throws {
        let words = PinLook(viewName: look.viewName, isOn: look.isOn, appName: look.appName)
        #expect(words.isEnabled == (look.appName != nil), "\(look)")
    }

    /// Input: the view on screen named "Chrome buttons", which is plural, pinned, and the app in front named "Chrome".
    /// Expected: the tooltip "Chrome buttons are pinned for Chrome". Why: the app view is named by its buttons, which
    /// are more than one, so the on words take "are" and not "is".
    @Test("on with an app and a plural view the words say are")
    func onWithAnAppAndAPluralViewTheWordsSayAre() throws {
        let look = PinLook(viewName: "Chrome buttons", isOn: true, appName: "Chrome", isPlural: true)
        #expect(look.tooltip == "Chrome buttons are pinned for Chrome")
    }

    /// Input: the view on screen named "Chrome buttons", plural, not the main view, and the app named "Chrome".
    /// Expected: the tooltip "Pin Chrome buttons for Chrome". Why: the off words take no verb, so a plural view reads
    /// the same as a single one.
    @Test("off with an app and a plural view the words name the buttons")
    func offWithAnAppAndAPluralViewTheWordsNameTheButtons() throws {
        let look = PinLook(viewName: "Chrome buttons", isOn: false, appName: "Chrome", isPlural: true)
        #expect(look.tooltip == "Pin Chrome buttons for Chrome")
    }
}
