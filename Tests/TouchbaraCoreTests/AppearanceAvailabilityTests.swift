import Testing

@testable import TouchbaraCore

/// Whether the Appearance controls can be used at all: with an invalid config every control is disabled and the
/// menu shows the reason as "Config: <reason>".
@Suite("Appearance availability")
struct AppearanceAvailabilityTests {
    /// Input: no file problem, nil. Expected: `controlsEnabled` true and `line` nil. Why: a config the app can
    /// read has nothing to say, so every Appearance control works and no line is shown.
    @Test("a config without a problem leaves every control enabled")
    func noProblemLeavesControlsEnabled() {
        let availability = AppearanceAvailability(fileProblem: nil)
        #expect(availability.controlsEnabled)
        #expect(availability.line == nil)
    }

    /// Input: the problem "The config file is not the expected shape.". Expected: the controls disabled and the
    /// line "Config: " followed by the problem as it is. Why: with a config the app cannot use, no Appearance
    /// control can be trusted, and the reason is the same line the menu shows.
    @Test("a problem disables every control and the line names it")
    func problemDisablesEveryControl() {
        let availability = AppearanceAvailability(fileProblem: "The config file is not the expected shape.")
        #expect(availability.controlsEnabled == false)
        #expect(availability.line == "Config: The config file is not the expected shape.")
    }

    /// Input: an empty problem "". Expected: the controls disabled and the line "Config: ". Why: an empty
    /// string is still a problem, so the controls are disabled and the line keeps its prefix; the empty text is
    /// not read as no problem at all.
    @Test("an empty problem is a problem and still disables the controls")
    func emptyProblemIsAProblem() {
        let availability = AppearanceAvailability(fileProblem: "")
        #expect(availability.controlsEnabled == false)
        #expect(availability.line == "Config: ")
    }

    /// Input: a problem that holds no em-dash, checked against the line of the report. Expected: no em-dash
    /// (U+2014). Why: the line is a plain sentence of the app, so it reads the same in every font.
    @Test("the line holds no em-dash")
    func lineHoldsNoEmDash() {
        let availability = AppearanceAvailability(fileProblem: "The keys are out of order.")
        #expect(availability.line?.contains("\u{2014}") == false)
    }
}
