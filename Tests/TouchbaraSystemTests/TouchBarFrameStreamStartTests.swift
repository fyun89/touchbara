import Testing

@testable import TouchbaraSystem

/// The stream's start returns the step that failed. The fakes stand in for the framework's three functions, so no
/// private symbol is called. Each test states its fakes, the result it expects and why.
@Suite("Touch Bar picture stream start")
struct TouchBarFrameStreamStartTests {
    /// Stands in for SLSDFRDisplayStreamCreate when it returns a stream object. The start tests never dereference it.
    static let createsStream: TouchBarFrameStream.CreateFunction = { _, _, _ in
        UnsafeMutableRawPointer(bitPattern: 0x1)
    }

    @Test("a create call that returns no stream reports that stream creation returned nil")
    func creationReturningNilIsReported() {
        // Input: a create function that returns nil, and working start and stop functions. Expected: start returns
        // the stream creation failure.
        let stream = TouchBarFrameStream(create: { _, _, _ in nil }, start: { _ in 0 }, stop: { _ in 0 })
        #expect(stream.start(onFrame: { _ in }) == .streamCreationReturnedNil)
    }

    @Test("a start call that returns an error code reports that code")
    func startErrorCodeIsReported() {
        // Input: a create function that returns a stream, and a start function that returns error code 1004.
        // Expected: start returns the failure with the code 1004, so the cause can be looked up.
        let stream = TouchBarFrameStream(
            create: TouchBarFrameStreamStartTests.createsStream, start: { _ in 1004 }, stop: { _ in 0 })
        #expect(stream.start(onFrame: { _ in }) == .startReturnedError(code: 1004))
    }

    @Test("a missing start symbol reports the unavailable symbol by name")
    func missingStartSymbolIsReported() {
        // Input: a create function, no start function and a stop function. Expected: start returns the failure that
        // names CGDisplayStreamStart as the unavailable symbol.
        let stream = TouchBarFrameStream(
            create: TouchBarFrameStreamStartTests.createsStream, start: nil, stop: { _ in 0 })
        #expect(stream.start(onFrame: { _ in }) == .unavailableSymbol("CGDisplayStreamStart"))
    }

    @Test("a stream that starts returns no failure")
    func successHasNoFailure() {
        // Input: working create, start and stop functions. Expected: start returns nil, which means the stream runs.
        let stream = TouchBarFrameStream(
            create: TouchBarFrameStreamStartTests.createsStream, start: { _ in 0 }, stop: { _ in 0 })
        #expect(stream.start(onFrame: { _ in }) == nil)
        stream.stop()
    }

    @Test("each failure step has a message that names the step")
    func messagesNameTheStep() {
        // Input: one failure of each kind. Expected: the fixed sentence for each, with the step in it. The bar and the
        // log show this sentence.
        #expect(
            TouchBarFrameStream.StartFailure.streamCreationReturnedNil.message
                == "The Touch Bar picture could not start: stream creation returned nil")
        #expect(
            TouchBarFrameStream.StartFailure.startReturnedError(code: 1004).message
                == "The Touch Bar picture could not start: start returned error code 1004")
        #expect(
            TouchBarFrameStream.StartFailure.unavailableSymbol("CGDisplayStreamStart").message
                == "The Touch Bar picture could not start: unavailable symbol: CGDisplayStreamStart")
    }

    @Test("a failed restore of the system status is added after the picture message, so both are shown")
    func restoreFailureFollowsThePictureMessage() {
        // Input: a stream creation failure and the text of a failed restore. Expected: the picture sentence, then the
        // restore text, in one line.
        let text = TouchBarFrameStream.StartFailure.streamCreationReturnedNil.message(
            restoreFailure: "Saved Touch Bar status failed")
        let expected = "The Touch Bar picture could not start: stream creation returned nil"
        #expect(text == expected + ". Saved Touch Bar status failed")
    }

    @Test("without a restore failure the message is the picture message alone")
    func noRestoreFailureKeepsThePictureMessage() {
        // Input: a stream creation failure and no restore failure. Expected: the picture sentence, unchanged.
        let failure = TouchBarFrameStream.StartFailure.streamCreationReturnedNil
        #expect(failure.message(restoreFailure: nil) == failure.message)
    }
}
