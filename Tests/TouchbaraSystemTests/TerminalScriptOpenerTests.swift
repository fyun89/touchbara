import Foundation
import Testing

@testable import TouchbaraSystem

/// The Terminal fallback opens a script file by its file URL and nothing else. A path with shell or
/// AppleScript text in it is only a file name: no command is built from it. The tests use a fake opener, so
/// no Terminal window opens.
@Suite("Terminal fallback opens the file by URL")
struct TerminalScriptOpenerTests {
    /// The Terminal application's file URL the tests give the opener.
    private static let terminalURL = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")

    /// Input: a plain script path and Terminal found. Expected: one open call, with the file's URL and Terminal as the
    /// application, and no failure reported. Why: the file is handed to Terminal as a file, never as text.
    @Test("a script is opened by its file URL with Terminal as the application")
    func opensTheFileByItsURL() {
        let opener = RecordingFileOpener()
        let failures = FailureBox()
        TerminalScriptOpener(opener: opener, terminalURL: Self.terminalURL).open(
            path: "/Users/me/bin/deploy.sh", onFailure: failures.record)
        #expect(opener.calls.count == 1)
        #expect(opener.calls.first?.urls == [URL(fileURLWithPath: "/Users/me/bin/deploy.sh")])
        #expect(opener.calls.first?.application == Self.terminalURL)
        #expect(failures.count == 0)
    }

    /// Input: a path with a command substitution, a semicolon, quotes and AppleScript words in its name. Expected: the
    /// file URL's path is that exact text, and the only thing the opener receives is that file URL. Why: a shell or
    /// AppleScript command built from the path would run the name as code.
    @Test("a path that looks like a command is only a file name")
    func commandLookingPathStaysAFileName() throws {
        let path = "/Users/me/bin/x; $(touch /tmp/owned) \"do shell script\" 'it''s'.sh"
        let opener = RecordingFileOpener()
        TerminalScriptOpener(opener: opener, terminalURL: Self.terminalURL).open(
            path: path, onFailure: { _ in })
        let url = try #require(opener.calls.first?.urls.first)
        #expect(opener.calls.first?.urls.count == 1)
        #expect(url.isFileURL)
        #expect(url.path == path)
    }

    /// Input: Terminal cannot be found. Expected: the failure is reported and the opener is never called. Why: with no
    /// application to open the file in, nothing may open, and the user is told why nothing appeared.
    @Test("without Terminal nothing opens and the failure is reported")
    func missingTerminalReportsAndOpensNothing() {
        let opener = RecordingFileOpener()
        let failures = FailureBox()
        TerminalScriptOpener(opener: opener, terminalURL: nil).open(
            path: "/Users/me/bin/deploy.sh", onFailure: failures.record)
        #expect(opener.calls.isEmpty)
        #expect(failures.count == 1)
    }

    /// Input: the system refuses the open with an error. Expected: that same error is reported. Why: a failed open
    /// must not look like a successful one.
    @Test("an error from the system is reported as it came")
    func openErrorIsReported() {
        let opener = RecordingFileOpener(failure: FakeOpenError.refused)
        let failures = FailureBox()
        TerminalScriptOpener(opener: opener, terminalURL: Self.terminalURL).open(
            path: "/Users/me/bin/deploy.sh", onFailure: failures.record)
        #expect(failures.errors.first as? FakeOpenError == .refused)
    }
}

/// An error the fake opener returns, so a test can see that it was passed on unchanged.
private enum FakeOpenError: Error, Equatable {
    case refused
}

/// Records each open the opener is asked for, and returns the failure it was built with.
private final class RecordingFileOpener: ScriptFileOpening, @unchecked Sendable {
    private(set) var calls: [(urls: [URL], application: URL)] = []
    private let failure: Error?

    init(failure: Error? = nil) {
        self.failure = failure
    }

    func open(
        _ urls: [URL], withApplicationAt applicationURL: URL, completion: @escaping @Sendable (Error?) -> Void
    ) {
        calls.append((urls: urls, application: applicationURL))
        completion(failure)
    }
}

/// Collects the failures the opener reports, so a test can count them and read them.
private final class FailureBox: @unchecked Sendable {
    private(set) var errors: [Error] = []

    var count: Int { errors.count }

    /// The closure the opener calls with a failure.
    var record: @Sendable (Error) -> Void {
        { [self] error in errors.append(error) }
    }
}
