import Foundation
import Testing

@testable import TouchbaraCore

/// The file form of one step of a Run Steps button: an object whose `type` is `keystroke`, `typeText`, `openURL` or
/// `wait`. A keystroke step is written as a keystroke button is. A typeText step holds `text` under the typeText rule,
/// an openURL step holds `url` under the step rule of `MacroRule`, and a wait step holds `ms`, which reads 300 when the
/// key is absent. Every value is judged when it is read, so a step that reads is a step that can run.
@Suite("macro step file form")
struct MacroStepCodingTests {
    /// One step of each kind, the samples of the round trip test. The Return key is the keystroke with key code 36.
    static let samples: [MacroStep] = [
        .keystroke(keyCode: 36, modifiers: []),
        .keystroke(keyCode: 53, modifiers: [.command]),
        .typeText("Approve"),
        .typeText("Grüße 你好 🙂"),
        .openURL(URL(string: "file:///Applications/Safari.app")!),
        .openURL(URL(string: "https://github.com")!),
        .wait(milliseconds: 300)
    ]

    /// Input: each sample step. Expected: encoding it and decoding the text gives the same step. Why: a saved
    /// macro must run the same steps on the next launch.
    @Test("each step kind survives an encode and decode round trip", arguments: MacroStepCodingTests.samples)
    func roundTrips(step: MacroStep) throws {
        let text = try encodeJSON(step)
        #expect(try decodeJSON(MacroStep.self, text) == step)
    }

    /// Input: the keystroke step with key code 36 and the Command modifier. Expected: the text
    /// `{"keyCode":36,"modifiers":["command"],"type":"keystroke"}`, with sorted keys. Why: a Press Keys step holds the
    /// same keys as a keystroke button, so the two read alike in the file.
    @Test("a keystroke step is written with its type, key code and modifiers")
    func keystrokeIsWrittenLikeAKeystrokeButton() throws {
        let text = try encodeJSON(MacroStep.keystroke(keyCode: 36, modifiers: [.command]))
        #expect(text == #"{"keyCode":36,"modifiers":["command"],"type":"keystroke"}"#)
    }

    /// Input: the wait step of 300 milliseconds. Expected: the text `{"ms":300,"type":"wait"}`. Why: the file names the
    /// wait's length `ms`, so a hand-written file uses the same key the writer does.
    @Test("a wait step is written with its type and ms")
    func waitIsWritten() throws {
        #expect(try encodeJSON(MacroStep.wait(milliseconds: 300)) == #"{"ms":300,"type":"wait"}"#)
    }

    /// Input: `{"type":"wait"}`, a wait with no `ms` key. Expected: the step is `.wait(milliseconds: 300)`. Why:
    /// 0.3 seconds is the default wait, so a hand-written wait needs no number.
    @Test("a wait with no ms key reads 300 milliseconds")
    func absentWaitReadsTheDefault() throws {
        #expect(try decodeJSON(MacroStep.self, #"{"type":"wait"}"#) == .wait(milliseconds: 300))
    }

    /// Input: the waits of 100 and 5,000 milliseconds, the two ends of the range. Expected: each decodes to the same
    /// number of milliseconds. Why: the limits are inclusive, so a wait of 0.1 or 5 seconds is allowed.
    @Test("a wait at either end of 100 to 5000 milliseconds is accepted", arguments: [100, 5_000])
    func waitEndsAreAccepted(milliseconds: Int) throws {
        let json = #"{"type":"wait","ms":\#(milliseconds)}"#
        #expect(try decodeJSON(MacroStep.self, json) == .wait(milliseconds: milliseconds))
    }

    /// Input: the waits of 0, 99, 5,001 and -1 milliseconds, just outside or far outside the range. Expected: each
    /// fails to decode. Why: a wait outside 0.1 to 5 seconds is refused, so a hand edit cannot stall a run.
    @Test("a wait outside 100 to 5000 milliseconds is refused", arguments: [0, 99, 5_001, -1])
    func waitOutsideTheRangeIsRefused(milliseconds: Int) {
        let json = #"{"type":"wait","ms":\#(milliseconds)}"#
        #expect(decodingProblem(MacroStep.self, json) != nil, "\(milliseconds) milliseconds was read")
    }

    /// Input: a wait whose `ms` is the text "300", or the fraction 300.5. Expected: each fails to decode. Why: a wait
    /// is a whole number of milliseconds, and a value of another kind is refused rather than guessed at.
    @Test("a wait whose ms is not a whole number is refused", arguments: [#""300""#, "300.5"])
    func nonIntegerWaitIsRefused(value: String) {
        #expect(decodingProblem(MacroStep.self, #"{"type":"wait","ms":\#(value)}"#) != nil)
    }

    /// Input: the key codes 0 and 65,535, the two ends of the 16-bit range. Expected: each decodes to a keystroke with
    /// that code and no modifiers. Why: a macOS virtual key code is 16 bits, and both ends are real codes.
    @Test("a keystroke key code at either end of 0 to 65535 is accepted", arguments: [0, 65_535])
    func keyCodeEndsAreAccepted(code: Int) throws {
        let json = #"{"type":"keystroke","keyCode":\#(code)}"#
        #expect(try decodeJSON(MacroStep.self, json) == .keystroke(keyCode: UInt16(code), modifiers: []))
    }

    /// Input: the key codes 65,536 and -1, just outside the range. Expected: each fails to decode. Why: a code that
    /// does not fit 16 bits names no key, so it is refused rather than wrapped around to another key.
    @Test("a keystroke key code outside 0 to 65535 is refused", arguments: [65_536, -1])
    func keyCodeOutsideTheRangeIsRefused(code: Int) {
        #expect(decodingProblem(MacroStep.self, #"{"type":"keystroke","keyCode":\#(code)}"#) != nil)
    }

    /// Input: `{"type":"teleport"}`, a step kind this version does not have. Expected: it fails to decode, and the
    /// message names the kind. Why: an unknown kind is refused, and the message says which one, so the user can
    /// find it.
    @Test("an unknown step kind is refused and the message names it")
    func unknownKindIsRefused() {
        let problem = decodingProblem(MacroStep.self, #"{"type":"teleport"}"#)
        #expect(problem?.contains("teleport") == true)
    }

    /// Input: `{"text":"Approve"}`, a step with no `type` key. Expected: it fails to decode. Why: the kind is the one
    /// key every step must have.
    @Test("a step with no type key is refused")
    func missingTypeIsRefused() {
        #expect(decodingProblem(MacroStep.self, #"{"text":"Approve"}"#) != nil)
    }

    /// Input: a typeText step whose text is empty, and one whose text holds a bell character. Expected: each fails
    /// to decode. Why: a step text follows the typeText rule, and a text that cannot be typed is refused.
    @Test(
        "a typeText step holds only text that can be typed",
        arguments: [
            #"{"type":"typeText","text":""}"#,
            #"{"type":"typeText","text":"bell\u0007break"}"#
        ])
    func typeTextStepFollowsTheTypeTextRule(json: String) {
        #expect(decodingProblem(MacroStep.self, json) != nil)
    }

    /// Input: a typeText step whose text holds a bell character and the word "secret". Expected: the step fails to
    /// decode, and the message does not repeat the text. Why: a refused phrase may be private, so no message shows it.
    @Test("a refused typeText step does not echo its text")
    func refusedTextIsNotEchoed() {
        let problem = decodingProblem(MacroStep.self, #"{"type":"typeText","text":"secret\u0007phrase"}"#)
        #expect(problem != nil)
        #expect(problem?.contains("secret") == false, "the refusal echoed the text: \(problem ?? "")")
    }

    /// Input: the openURL steps `file:///Applications/Safari.app`, `https://github.com` and `http://example.com`.
    /// Expected: each decodes to an openURL step with that address. Why: a step may open an app bundle or a web
    /// address, and nothing else.
    @Test(
        "a step URL to an app bundle or a web address is accepted",
        arguments: ["file:///Applications/Safari.app", "https://github.com", "http://example.com"])
    func allowedStepURLsDecode(text: String) throws {
        let json = #"{"type":"openURL","url":"\#(text)"}"#
        #expect(try decodeJSON(MacroStep.self, json) == .openURL(URL(string: text)!))
    }

    /// Input: the openURL steps for a script ending in `.command` or `.sh`, a mail link, a custom app scheme and a
    /// plain document. Expected: each fails to decode. Why: a step must not run a script, start another app's
    /// scheme or open a document.
    @Test(
        "a step URL that is a script, a mail link, a custom scheme or a document is refused",
        arguments: [
            "file:///Users/me/bin/deploy.command",
            "file:///Users/me/bin/deploy.sh",
            "mailto:someone@example.com",
            "x-custom://run",
            "file:///Users/me/notes.txt"
        ])
    func refusedStepURLsDoNotDecode(text: String) {
        let json = #"{"type":"openURL","url":"\#(text)"}"#
        #expect(decodingProblem(MacroStep.self, json) != nil, "\(text) was read")
    }

    /// Input: `{"type":"openURL","url":""}`, an openURL step with an empty address. Expected: it fails to decode.
    /// Why: an empty text names no address, so there is nothing to open.
    @Test("an openURL step with an empty address is refused")
    func emptyStepURLIsRefused() {
        #expect(decodingProblem(MacroStep.self, #"{"type":"openURL","url":""}"#) != nil)
    }
}
