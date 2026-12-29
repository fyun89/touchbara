import Testing

@testable import TouchbaraCore

/// The policy a test reads: `seconds` to wait, and `clicks` for what a press does. The defaults are the two
/// values the config file starts at, so `policy()` is the policy of a file that names nothing.
private func policy(_ seconds: Int = 5, _ clicks: ReturnClicks = .one) -> ReturnPolicy {
    ReturnPolicy(seconds: seconds, clicks: clicks)
}

/// A copy of the default config document with `bar.returnSeconds` set to `seconds` and `bar.returnClicks`
/// set to `clicks`, and every other field left as the defaults leave it.
private func configDocument(_ seconds: Int, _ clicks: ReturnClicks) -> ConfigDocument {
    var copy = ConfigDocument.defaults
    copy.returnSeconds = seconds
    copy.returnClicks = clicks
    return copy
}

/// The two config settings that decide when a temporary view goes back to the main view: how long to wait and
/// what a press counts as. The policy is a plain value built from those two, with no clock and no view.
@Suite("The return policy")
struct ReturnPolicyTests {
    // Input: `ReturnPolicy()` with nothing given, and the two defaults of the config file. Expected: 5
    // seconds and one click. Why: those are the values the config file starts at, so a policy made in code
    // returns exactly like a file that names nothing.
    @Test("a new policy waits five seconds and takes one click")
    func aNewPolicyWaitsFiveSecondsAndTakesOneClick() throws {
        let testPolicy = policy()
        #expect(testPolicy.seconds == 5)
        #expect(testPolicy.seconds == ConfigDocument.defaultReturnSeconds)
        #expect(testPolicy.clicks == .one)
        #expect(testPolicy.clicks == ConfigDocument.defaultReturnClicks)
    }

    // Input: a copy of the default document with 30 seconds and `.two`, read by `ReturnPolicy(document)`.
    // Expected: 30 seconds and two clicks. Why: the policy takes `bar.returnSeconds` and `bar.returnClicks`
    // and nothing else, so the settings of a loaded file are what the timer runs with.
    @Test("a policy made from a document takes its two return fields")
    func aPolicyMadeFromADocumentTakesItsTwoReturnFields() throws {
        let testPolicy = ReturnPolicy(configDocument(30, .two))
        #expect(testPolicy.seconds == 30)
        #expect(testPolicy.clicks == .two)
    }

    // Input: a policy of 5 seconds with each of the four click settings in turn. Expected: a limit of 1 for
    // `.one`, 2 for `.two`, and no limit for `.timer` and `.off`. Why: the limit is the number of counted
    // presses that sends the view back, and only the click settings that count presses have one.
    @Test("the click limit follows the click setting", arguments: [ReturnClicks.off, .one, .two, .timer])
    func theClickLimitFollowsTheClickSetting(clicks: ReturnClicks) throws {
        let testPolicy = policy(5, clicks)
        switch clicks {
        case .one:
            #expect(testPolicy.clickLimit == 1)
        case .two:
            #expect(testPolicy.clickLimit == 2)
        case .timer, .off:
            #expect(testPolicy.clickLimit == nil)
        }
    }

    // Input: a policy of 5 seconds with each of the four click settings in turn. Expected: `false` for `.off`
    // only, and `true` for the other three. Why: `.off` is the one setting that never returns on its own, so
    // it is the only policy a timer refuses to run with.
    @Test("only off never returns on its own", arguments: [ReturnClicks.off, .one, .two, .timer])
    func onlyTheOffSettingNeverReturnsAutomatically(clicks: ReturnClicks) throws {
        let testPolicy = policy(5, clicks)
        switch clicks {
        case .off:
            #expect(testPolicy.returnsAutomatically == false)
        case .one, .two, .timer:
            #expect(testPolicy.returnsAutomatically == true)
        }
    }
}
