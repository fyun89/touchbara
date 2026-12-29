import Foundation
import Testing

@testable import TouchbaraCore

/// The file form of the steps action, `{"type":"steps","steps":[...]}`. Its steps are read one by one as `MacroStep`
/// values, and the list as a whole must pass `MacroRule.stepsProblem`: one to twenty steps, and at most 30,000
/// milliseconds of waiting in all. A refusal names the rule and never repeats the text of a step.
@Suite("steps action file form")
struct BarActionStepsCodingTests {
    /// The file text of a steps action whose steps are `steps`, each given as its JSON text.
    private static func stepsFile(_ steps: [String]) -> String {
        #"{"type":"steps","steps":[\#(steps.joined(separator: ","))]}"#
    }

    /// The JSON text of a wait step of `milliseconds`.
    private static func wait(_ milliseconds: Int) -> String {
        #"{"type":"wait","ms":\#(milliseconds)}"#
    }

    /// Input: a steps action of a wait step and a typeText step. Expected: encoding it and decoding the text gives
    /// the same action. Why: a saved macro must run the same steps on the next launch.
    @Test("a steps action survives an encode and decode round trip")
    func roundTrips() throws {
        let action = BarAction.steps([.wait(milliseconds: 300), .typeText("Approve")])
        #expect(try decodeJSON(BarAction.self, try encodeJSON(action)) == action)
    }

    /// Input: a steps action of one wait step of 300 milliseconds. Expected: the text
    /// `{"steps":[{"ms":300,"type":"wait"}],"type":"steps"}`, with sorted keys. Why: the list is written under the key
    /// `steps`, and each step is written as a macro step is, so a saved file reads back the same way.
    @Test("a steps action is written with its type and its steps list")
    func stepsAreWritten() throws {
        let text = try encodeJSON(BarAction.steps([.wait(milliseconds: 300)]))
        #expect(text == #"{"steps":[{"ms":300,"type":"wait"}],"type":"steps"}"#)
    }

    /// Input: `{"type":"steps","steps":[]}`, a steps action with no steps. Expected: it fails to decode with the count
    /// rule's message. Why: a Run Steps button holds at least one step, so an empty list is refused rather than read
    /// as a button that does nothing.
    @Test("a steps action with no steps is refused and the message names the count rule")
    func emptyStepsAreRefused() {
        let problem = decodingProblem(BarAction.self, #"{"type":"steps","steps":[]}"#)
        #expect(problem?.contains("1 to 20 steps") == true, "\(problem ?? "")")
    }

    /// Input: a steps action of 20 wait steps, the most a button may hold. Expected: it decodes to the same 20 steps.
    /// Why: the count is inclusive, so a button with twenty steps is a valid button.
    @Test("a steps action of 20 steps is read")
    func twentyStepsAreRead() throws {
        let steps = Array(repeating: Self.wait(300), count: 20)
        let action = try decodeJSON(BarAction.self, Self.stepsFile(steps))
        #expect(action == .steps(Array(repeating: MacroStep.wait(milliseconds: 300), count: 20)))
    }

    /// Input: a steps action of 21 wait steps, one over the limit of twenty. Expected: it fails to decode, and the
    /// message names the count rule. Why: a Run Steps button holds at most twenty steps, however the file is written.
    @Test("a steps action of 21 steps is refused and the message names the count rule")
    func twentyOneStepsAreRefused() {
        let steps = Array(repeating: Self.wait(300), count: 21)
        let problem = decodingProblem(BarAction.self, Self.stepsFile(steps))
        #expect(problem?.contains("1 to 20 steps") == true, "\(problem ?? "")")
    }

    /// Input: six wait steps of 5,000 milliseconds, which add up to exactly 30,000. Expected: the action decodes.
    /// Why: the total is inclusive, so a run may wait the whole 30 seconds.
    @Test("a steps action whose waits add up to exactly 30,000 milliseconds is read")
    func totalWaitAtTheLimitIsRead() throws {
        let steps = Array(repeating: Self.wait(5_000), count: 6)
        let action = try decodeJSON(BarAction.self, Self.stepsFile(steps))
        #expect(action == .steps(Array(repeating: MacroStep.wait(milliseconds: 5_000), count: 6)))
    }

    /// Input: six wait steps of 5,000 milliseconds and one of 100, which add up to 30,100. Expected: it fails to
    /// decode, and the message names the total wait rule. Why: one run never waits longer than 30 seconds in all,
    /// however the waits are split between the steps.
    @Test(
        "a steps action whose waits add up to 30,100 milliseconds is refused and the message names the total")
    func totalWaitOverTheLimitIsRefused() {
        let steps = Array(repeating: Self.wait(5_000), count: 6) + [Self.wait(100)]
        let problem = decodingProblem(BarAction.self, Self.stepsFile(steps))
        #expect(problem?.contains("30000 milliseconds") == true, "\(problem ?? "")")
    }

    /// Input: 21 typeText steps that each hold the word "secret", which breaks the count rule, and a steps action
    /// with one typeText step whose text holds a bell character beside the word "secret". Expected: each list fails
    /// to decode, and no message repeats the word. Why: a refusal names the rule only, so a phrase that may be
    /// private never shows in a message.
    @Test("a refused steps list does not echo the text of its steps")
    func refusedListDoesNotEchoItsText() {
        let secretStep = #"{"type":"typeText","text":"secret"}"#
        let countRefused = Array(repeating: secretStep, count: 21)
        let bellStep = [#"{"type":"typeText","text":"secret\u0007phrase"}"#]
        for steps in [countRefused, bellStep] {
            let problem = decodingProblem(BarAction.self, Self.stepsFile(steps))
            #expect(problem != nil)
            #expect(problem?.contains("secret") == false, "the refusal echoed the text: \(problem ?? "")")
        }
    }
}
