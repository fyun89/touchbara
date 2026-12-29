import Testing

@testable import TouchbaraCore

/// The question asked before script buttons turn on. Turning on asks first, with Cancel as the default
/// answer, and turning off acts at once. Only Turn On changes the switch.
@Suite("Turn-on alert for script buttons")
struct ScriptSwitchAlertTests {
    /// Input: the alert's words. Expected: the title and the body, word for word. Why: the user reads these
    /// words before choosing, so they must match the approved copy.
    @Test("the alert shows the title and the body word for word")
    func alertWordsMatchTheSpec() {
        #expect(ScriptSwitchAlert.messageText == "Turn on script buttons?")
        #expect(
            ScriptSwitchAlert.informativeText
                == "A script button runs a file on this Mac with your permissions. Only turn this on for scripts you "
                + "wrote or trust. Touchbara runs only files you choose in the button builder, and asks again when a "
                + "file changes.")
    }

    /// Input: the alert's buttons in the order they are added. Expected: Cancel first, then Turn On, with the titles
    /// "Cancel" and "Turn On". Why: the first button added is the one Return presses, so Cancel is listed first.
    @Test("the buttons are Cancel first and then Turn On")
    func buttonsAreCancelThenTurnOn() {
        #expect(ScriptSwitchAlert.buttons == [.cancel, .turnOn])
        #expect(ScriptSwitchAlert.buttons.map(ScriptSwitchAlert.title(for:)) == ["Cancel", "Turn On"])
    }

    /// Input: the default answer of the alert. Expected: Cancel. Why: Return and Esc both mean Cancel, so a
    /// reflexive Return never turns script buttons on.
    @Test("Cancel is the default answer")
    func cancelIsTheDefault() {
        #expect(ScriptSwitchAlert.defaultAnswer == .cancel)
        #expect(ScriptSwitchAlert.buttons.first == ScriptSwitchAlert.defaultAnswer)
    }

    /// Input: the switch moved from off to on, and from on to off, and each to the same value. Expected: only off to
    /// on asks first. Why: turning on is the one change that needs the alert, and turning off acts at once.
    @Test("only turning on asks first")
    func onlyTurningOnAsks() {
        #expect(ScriptSwitchAlert.asksFirst(current: false, proposed: true))
        #expect(!ScriptSwitchAlert.asksFirst(current: true, proposed: false))
        #expect(!ScriptSwitchAlert.asksFirst(current: true, proposed: true))
        #expect(!ScriptSwitchAlert.asksFirst(current: false, proposed: false))
    }

    /// Input: Turn On answered from off, and Cancel answered from off and from on. Expected: Turn On gives on, and
    /// Cancel leaves the switch as it was. Why: only Turn On changes the switch.
    @Test("Turn On turns the switch on and Cancel leaves it as it was")
    func onlyTurnOnChangesTheSwitch() {
        #expect(ScriptSwitchAlert.switchAfter(.turnOn, current: false) == true)
        #expect(ScriptSwitchAlert.switchAfter(.cancel, current: false) == false)
        #expect(ScriptSwitchAlert.switchAfter(.cancel, current: true) == true)
    }
}
