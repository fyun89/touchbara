import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The notice Edit Bar gives when it finds the file unusable. The notice carries the plain
/// reason, never the folder path, because a notification can show on a locked screen.
@Suite("Edit Bar notice for a file it cannot use")
struct EditConfigReportTests {
    /// A path that the fake files answer for. Nothing is read from disk.
    private static let url = URL(fileURLWithPath: "/fixture/config.json")

    /// Input: a file with an unknown item type. Expected: Edit Bar is off and the notice is the reader's
    /// reason. Why: Edit Bar finds the file unusable, so the notice is raised with that reason.
    @Test("a file that cannot be used gives its reason as the notice")
    func unusableFileGivesItsReason() {
        let bytes = Data(#"{"version":2,"unused":[{"type":"gizmo","id":"x"}]}"#.utf8)
        let report = EditConfigEntry.report(fileURL: Self.url, access: ScriptedFiles(.success(bytes)))
        #expect(report.issue == .unusable(reason: "unknown item type 'gizmo'"))
        guard case .invalid = report.entry else {
            Issue.record("expected Edit Bar to be off, got \(report.entry)")
            return
        }
    }

    /// Input: no file. Expected: the missing entry and no notice. Why: a missing file is not a problem, since
    /// a save creates it.
    @Test("a missing file has no notice")
    func missingFileHasNoNotice() {
        let report = EditConfigEntry.report(fileURL: Self.url, access: ScriptedFiles(.success(nil)))
        #expect(report.entry == .missing)
        #expect(report.issue == nil)
    }

    /// Input: a file the launch gate blocks. Expected: the gate's message and no notice. Why: the gate's text
    /// is a menu line for a blocked run, not a plain reason, so it is not raised.
    @Test("a file the launch gate blocks has the gate's message and no notice")
    func blockedFileHasNoNotice() {
        let blocked = ConfigFileAccessBlocked(message: "Config is blocked for this run.")
        let report = EditConfigEntry.report(fileURL: Self.url, access: ScriptedFiles(.failure(blocked)))
        #expect(report.entry == .invalid(message: "Config is blocked for this run."))
        #expect(report.issue == nil)
    }

    /// Input: a file that cannot be read. Expected: a notice whose reason starts with the words of the read
    /// failure and has no folder path. Why: a read failure is an error too, and the notice must not show the
    /// path.
    @Test("a file that cannot be read gives a notice with the reason and no folder path")
    func unreadableFileGivesANotice() {
        let report = EditConfigEntry.report(
            fileURL: Self.url, access: ScriptedFiles(.failure(CocoaError(.fileReadNoPermission))))
        guard case .unusable(let reason)? = report.issue else {
            Issue.record("expected an unusable notice, got \(String(describing: report.issue))")
            return
        }
        #expect(reason.hasPrefix("the file could not be read: "))
        #expect(!reason.contains(Self.url.path))
    }

    /// Input: an old-format file. Expected: Edit Bar is off with the old-format message and no notice. Why:
    /// the launch flow asks about the old format, so Edit Bar does not raise a second question.
    @Test("the old format has no notice here, because the launch flow asks about it")
    func oldFormatHasNoNotice() {
        let bytes = Data(#"{"functionKeys":[]}"#.utf8)
        let report = EditConfigEntry.report(fileURL: Self.url, access: ScriptedFiles(.success(bytes)))
        #expect(report.issue == nil)
        guard case .invalid(let message) = report.entry else {
            Issue.record("expected Edit Bar to be off, got \(report.entry)")
            return
        }
        #expect(message.contains("is in the old format"))
    }
}

/// A config file access that gives the result it was built with: bytes, no file, or an error. It never reads
/// disk.
private final class ScriptedFiles: ConfigFileAccess {
    private let result: Result<Data?, any Error>

    init(_ result: Result<Data?, any Error>) {
        self.result = result
    }

    func read(_ url: URL) throws -> Data? {
        try result.get()
    }

    func write(_ data: Data, to url: URL) throws {}
}
