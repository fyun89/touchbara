import Testing

@testable import TouchbaraCore

/// The warnings of a usable config file in the status menu's problem block: one line per warning, in the
/// order the file was read in, and none at all when the file has nothing to report.
@Suite("The config warnings in the problem block")
struct StatusProblemWarningsTests {
    /// Input: a usable file whose only problems are two bad values, with everything else granted. Expected:
    /// two notes, "Config: " in front of the first warning and of the second, in that order. Why: a config
    /// file that can still be used has to say what it does not use, and the menu keeps the order the reader
    /// found the warnings in.
    @Test("two warnings give two config notes in the order they were read")
    func twoWarningsGiveTwoConfigNotes() {
        let heightWarning = "bar.height 500 is outside 30 to 60. This run uses 40."
        let styleWarning = "appearance.style 'neon' is not classic or glass. This run uses classic."
        let input = StatusProblemInput(
            accessibilityGranted: true, screenRecordingGranted: true,
            configWarnings: [heightWarning, styleWarning])
        let entries = StatusProblemEntries.make(input)
        #expect(entries.map(\.kind) == [.note, .note])
        #expect(entries.map(\.text) == ["Config: \(heightWarning)", "Config: \(styleWarning)"])
    }

    /// Input: everything granted, with a config note, a config problem, two warnings, one missing switch
    /// target and an edit notice. Expected: the texts in the order note, problem, warning 1, warning 2,
    /// target, edit. Why: a warning belongs to the config, so it follows the config problem and comes before
    /// the other config lines, and the edit notice stays last of the config and target lines.
    @Test("the warnings follow the config problem and come before the other lines")
    func warningsFollowTheConfigProblem() {
        let heightWarning = "bar.height 500 is outside 30 to 60. This run uses 40."
        let styleWarning = "appearance.style 'neon' is not classic or glass. This run uses classic."
        let input = StatusProblemInput(
            accessibilityGranted: true, screenRecordingGranted: true,
            configNote: "Config: kept as a backup.",
            configProblem: "the file could not be read", configWarnings: [heightWarning, styleWarning],
            missingSwitchTargets: ["goes nowhere"], editNotice: "three items moved")
        #expect(
            StatusProblemEntries.make(input).map(\.text) == [
                "Config: kept as a backup.",
                "Config: the file could not be read",
                "Config: \(heightWarning)",
                "Config: \(styleWarning)",
                "Config: goes nowhere",
                "Edit: three items moved"
            ])
    }

    /// Input: everything granted and every optional part left out, so `configWarnings` holds no warning.
    /// Expected: no entries at all. Why: a config file with nothing to report adds no line, so the menu
    /// shows no empty problem block and no empty separator.
    @Test("no warnings add no line")
    func noWarningsAddNoLine() {
        let input = StatusProblemInput(accessibilityGranted: true, screenRecordingGranted: true)
        #expect(input.configWarnings == [])
        #expect(StatusProblemEntries.make(input) == [])
    }
}
