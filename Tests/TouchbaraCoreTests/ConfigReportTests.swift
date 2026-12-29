import Foundation
import Testing

@testable import TouchbaraCore

/// The report of a load: the result the app acts on, and the notice issue for a file that is not used.
/// The issue carries the file's plain reason and no folder path, because a notification can show on a locked
/// screen.
@Suite("Config load report")
struct ConfigReportTests {
    /// Input: a version 2 file with only its version. Expected: the file loads and the report has no issue.
    /// Why: a usable file raises no notice.
    @Test("a usable file has no notice")
    func usableFileHasNoIssue() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Data(#"{"version":2}"#.utf8).write(to: file)
            let report = ConfigStore(fileURL: file).report()
            #expect(report.issue == nil)
            #expect(report.result == .loaded(ConfigDocument.defaults))
        }
    }

    /// Input: a file whose bar height is text. Expected: the file loads with a warning, and the report has no
    /// issue. Why: each warning is raised on its own, so the file's notice stays empty.
    @Test("a file with warnings has no notice of its own")
    func warnedFileHasNoIssue() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Data(#"{"version":2,"bar":{"height":"tall"}}"#.utf8).write(to: file)
            let report = ConfigStore(fileURL: file).report()
            #expect(report.issue == nil)
            guard case .loadedWithWarnings = report.result else {
                Issue.record("expected a file with warnings, got \(report.result)")
                return
            }
        }
    }

    /// Input: a file with an unknown item type. Expected: the issue is the reader's reason, and the message
    /// keeps the path while the issue does not. Why: the notice names the file name and the reason only
    /// (privacy rule).
    @Test("an unusable file's issue has the plain reason and no folder path")
    func unusableFileIssueHasNoPath() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Data(#"{"version":2,"unused":[{"type":"gizmo","id":"x"}]}"#.utf8).write(to: file)
            let report = ConfigStore(fileURL: file).report()
            #expect(report.issue == .unusable(reason: "unknown item type 'gizmo'"))
            guard case .invalid(_, let message) = report.result else {
                Issue.record("expected an invalid file, got \(report.result)")
                return
            }
            #expect(message.contains(file.path))
            #expect(!String(describing: report.issue).contains(file.path))
        }
    }

    /// Input: a version 3 file. Expected: the issue is the newer-version notice. Why: a file from a newer
    /// Touchbara has its own notice, and it is never overwritten.
    @Test("a file from a newer Touchbara has the newer-version issue")
    func newerFileHasTheNewerIssue() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Data(#"{"version":3}"#.utf8).write(to: file)
            #expect(ConfigStore(fileURL: file).report().issue == .newerVersion)
        }
    }

    /// Input: a config file whose folder cannot be created, because a file stands where the folder should be.
    /// Expected: the default file is not written, and the issue is a failed write with a reason. Why: a save
    /// that cannot be written raises a notice too.
    @Test("a default file that cannot be written has a failed-write issue")
    func unwritableDefaultHasAFailedWriteIssue() throws {
        try withTemporaryDirectory { directory in
            let blocker = directory.appending(path: "blocker")
            try Data("not a folder".utf8).write(to: blocker)
            let report = ConfigStore(fileURL: blocker.appending(path: "config.json")).report()
            guard case .failedWrite(let reason)? = report.issue else {
                Issue.record("expected a failed-write issue, got \(String(describing: report.issue))")
                return
            }
            #expect(!reason.isEmpty)
            guard case .invalid = report.result else {
                Issue.record("expected an invalid file, got \(report.result)")
                return
            }
        }
    }

    /// Input: the newer-version reason, and any other refused reason. Expected: only the newer reason gives
    /// the newer-version issue. Why: one place decides the issue for a refused file.
    @Test("a refused file is a newer file only for the newer reason")
    func refusedFileMapping() {
        #expect(ConfigIssue.refusedFile(ConfigParser.newerVersionReason) == .newerVersion)
        #expect(ConfigIssue.refusedFile("missing version") == .unusable(reason: "missing version"))
    }
}
