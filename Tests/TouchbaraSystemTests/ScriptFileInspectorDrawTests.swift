import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// What the draw-time read reports about a script file: whether it exists, whether its executable bit is set,
/// its size, its modification time and its first line. A draw never reads a hash.
@Suite("Draw-time facts of a script file")
struct ScriptFileInspectorDrawTests {
    /// Input: a path with no file at it, and a script in the same folder (control). Expected: the missing path
    /// reads as not existing and the script as existing, with no error. Why: a missing script is a state the
    /// bar shows, not an error that stops the bar from drawing.
    @Test("a missing path reads as missing, without an error")
    func missingPathIsMissing() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\n", named: "present.sh", in: folder)
            let inspector = ScriptFileInspector()
            #expect(inspector.drawFacts(atPath: script.path).exists, "the control must exist")
            let absent = folder.appending(path: "absent.sh").path
            #expect(inspector.drawFacts(atPath: absent).exists == false)
        }
    }

    /// Input: a script whose contents are "#!/bin/sh" and "echo hi", with its modification time set to a whole
    /// second and the executable bit set. Expected: it exists and is executable, its size is the byte count of
    /// its contents, its modification time is the one set, its first line is "#!/bin/sh", and it has no hash.
    /// Why: these are the facts the draw compares with the approval, and a draw reads no more than that.
    @Test("a present executable script reports its size, time, executable bit and first line, and no hash")
    func presentScriptReportsItsFacts() throws {
        try withTemporaryDirectory { folder in
            let contents = "#!/bin/sh\necho hi\n"
            let script = try writeScript(contents, named: "deploy.sh", in: folder)
            let stamp = wholeSecondNow()
            try setModified(stamp, of: script)
            let facts = ScriptFileInspector().drawFacts(atPath: script.path)
            #expect(facts.exists)
            #expect(facts.isExecutable)
            #expect(facts.size == Int64(contents.utf8.count))
            #expect(facts.modificationDate == stamp)
            #expect(facts.firstLine == "#!/bin/sh")
            #expect(facts.contentHash == nil, "a draw never hashes")
        }
    }

    /// Input: a script with mode 0o644 (control: the same script with mode 0o755). Expected: it exists and is
    /// not executable, and the control is executable. Why: a file without the executable bit cannot run, and
    /// the rule must see that.
    @Test("a script without the executable bit is not executable")
    func scriptWithoutExecutableBitIsNotExecutable() throws {
        try withTemporaryDirectory { folder in
            let plain = try writeScript("#!/bin/sh\n", named: "plain.sh", in: folder, mode: 0o644)
            let runnable = try writeScript("#!/bin/sh\n", named: "runnable.sh", in: folder, mode: 0o755)
            let inspector = ScriptFileInspector()
            #expect(inspector.drawFacts(atPath: runnable.path).isExecutable, "the control must be executable")
            let facts = inspector.drawFacts(atPath: plain.path)
            #expect(facts.exists)
            #expect(facts.isExecutable == false)
        }
    }

    /// Input: a script whose first line is "#!/bin/sh" and whose second line is "osascript" (control: the file
    /// exists). Expected: the first line is "#!/bin/sh" only. Why: only the first line names the interpreter,
    /// so text on a later line is never read as one.
    @Test("the first line is the only line read for the #! check")
    func firstLineIsOnlyTheFirstLine() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\nosascript\n", named: "two.sh", in: folder)
            let facts = ScriptFileInspector().drawFacts(atPath: script.path)
            #expect(facts.exists, "the control must exist")
            #expect(facts.firstLine == "#!/bin/sh")
        }
    }

    /// Input: a folder named "deploy.sh" with the executable bit set (control: a file named "ok.sh" with the
    /// same bit). Expected: the folder exists and is not executable, and the file is executable. Why: a folder
    /// is not a script, so a folder is never runnable whatever its bits say (fail closed).
    @Test("a folder named like a script is never executable")
    func folderIsNeverExecutable() throws {
        try withTemporaryDirectory { folder in
            let directory = folder.appending(path: "deploy.sh", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try setPermissions(0o755, of: directory)
            let file = try writeScript("#!/bin/sh\n", named: "ok.sh", in: folder)
            let inspector = ScriptFileInspector()
            #expect(inspector.drawFacts(atPath: file.path).isExecutable, "the control must be executable")
            let facts = inspector.drawFacts(atPath: directory.path)
            #expect(facts.exists)
            #expect(facts.isExecutable == false)
        }
    }

    /// Input: a script whose first line is "#!/usr/bin/osascript " followed by 2000 bytes of "x" with no line break
    /// (control: "#!/bin/sh", a line break, then the same 2000 bytes). Expected: the first line is its first 1024
    /// bytes, still starts with the `#!` line and still names osascript; the control's first line is "#!/bin/sh".
    /// Why: a draw reads the first line of every script on each redraw, so the read stops at 1024 bytes however long
    /// the line is.
    @Test("the first line is read to 1024 bytes at most")
    func firstLineIsReadToTheLimit() throws {
        try withTemporaryDirectory { folder in
            let head = "#!/usr/bin/osascript "
            let tail = String(repeating: "x", count: 2_000)
            let long = try writeScript(head + tail, named: "long.sh", in: folder)
            let facts = ScriptFileInspector().drawFacts(atPath: long.path)
            #expect(facts.firstLine?.utf8.count == 1_024, "the read stops at 1024 bytes")
            #expect(facts.firstLine?.hasPrefix(head) == true, "the start of the line is kept")
            #expect(ScriptRule.isAppleScript(path: long.path, firstLine: facts.firstLine))
            let short = try writeScript("#!/bin/sh\n" + tail, named: "short.sh", in: folder)
            let control = ScriptFileInspector().drawFacts(atPath: short.path)
            #expect(control.firstLine == "#!/bin/sh", "the control: a line break ends the read")
        }
    }

    /// Input: a script whose first line is "#!/usr/bin/osascript" and ends in a carriage return, then a line feed.
    /// Expected: the first line is "#!/usr/bin/osascript" without the carriage return, and the `#!` check refuses it.
    /// Why: a script saved with Windows line endings must not hide osascript behind a carriage return (fail closed).
    @Test("a first line that ends in a carriage return is read without it")
    func carriageReturnIsNotPartOfTheFirstLine() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/usr/bin/osascript\r\necho hi\r\n", named: "crlf.sh", in: folder)
            let facts = ScriptFileInspector().drawFacts(atPath: script.path)
            #expect(facts.firstLine == "#!/usr/bin/osascript")
            #expect(ScriptRule.isAppleScript(path: script.path, firstLine: facts.firstLine))
        }
    }

    /// Input: a script whose first line is "#!/usr/bin/osascript " followed by 400 euro signs (three bytes each) and no
    /// line break, so the 1024-byte read ends inside a character. Expected: the first line keeps its start, and it
    /// still names osascript. Why: a read cut inside a character must not hide the osascript name (fail closed);
    /// each byte is one character, so a cut never leaves the line unreadable.
    @Test("a first line cut inside a multi-byte character keeps its start and still names osascript")
    func lineCutInsideACharacterStillReadsAsText() throws {
        try withTemporaryDirectory { folder in
            let euros = String(repeating: "\u{20AC}", count: 400)
            let script = try writeScript("#!/usr/bin/osascript " + euros, named: "cut.sh", in: folder)
            let facts = ScriptFileInspector().drawFacts(atPath: script.path)
            #expect(
                facts.firstLine?.hasPrefix("#!/usr/bin/osascript ") == true, "the line is still read as text")
            #expect(ScriptRule.isAppleScript(path: script.path, firstLine: facts.firstLine))
        }
    }

    /// Input: a script whose first line is "#!/usr/bin/osascript", a space and the byte 0xFF, then a line break.
    /// Expected: the first line keeps every byte as one character ("#!/usr/bin/osascript", a space, U+00FF), and the
    /// `#!` check names osascript. Why: a byte that is not UTF-8 must not hide the osascript name (fail closed).
    @Test("a first line that is not UTF-8 keeps its bytes, so the osascript name is still seen")
    func lineThatIsNotUTF8StillNamesOsascript() throws {
        try withTemporaryDirectory { folder in
            var bytes = Array("#!/usr/bin/osascript ".utf8)
            bytes += [0xFF, 0x0A]
            let url = folder.appending(path: "binary.sh")
            try Data(bytes).write(to: url)
            try setPermissions(0o755, of: url)
            let facts = ScriptFileInspector().drawFacts(atPath: url.path)
            #expect(facts.firstLine == "#!/usr/bin/osascript \u{FF}")
            #expect(ScriptRule.isAppleScript(path: url.path, firstLine: facts.firstLine))
        }
    }

    /// Input: a file of 1100 bytes of 0xFF with no line break. Expected: the first line is the first 1024 bytes, one
    /// character per byte, so 1024 characters. Why: the read stops at the limit even for a line that is
    /// not UTF-8.
    @Test("a long first line that is not UTF-8 is read to the limit, one character per byte")
    func longLineThatIsNotUTF8IsReadToTheLimit() throws {
        try withTemporaryDirectory { folder in
            let url = folder.appending(path: "noise.sh")
            try Data(repeating: 0xFF, count: 1_100).write(to: url)
            try setPermissions(0o755, of: url)
            #expect(ScriptFileInspector().drawFacts(atPath: url.path).firstLine?.count == 1_024)
        }
    }

    /// Input: the empty path (control: the absolute path of a present file). Expected: the empty path reads as missing,
    /// with no file named. Why: an empty path would otherwise be read as the working folder, which is not a script
    /// (fail closed).
    @Test("an empty path is never read as the working folder")
    func emptyPathIsMissing() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\n", named: "present.sh", in: folder)
            let inspector = ScriptFileInspector()
            #expect(inspector.drawFacts(atPath: script.path).exists, "the control: the file exists")
            let facts = inspector.drawFacts(atPath: "")
            #expect(facts.exists == false)
            #expect(facts.resolvedPath == nil)
        }
    }

    /// Input: the path of a present script followed by a NUL byte and ".scpt" (control: the path without the NUL).
    /// Expected: the NUL path reads as missing, and the control exists. Why: the system reads a path only up to a NUL
    /// byte, so a draw must not read the script before the NUL for a path that names something else (fail closed).
    @Test("a path with a NUL byte reads as missing, not as the file before the NUL byte")
    func pathWithNulByteReadsAsMissing() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\n", named: "present.sh", in: folder)
            let inspector = ScriptFileInspector()
            #expect(inspector.drawFacts(atPath: script.path).exists, "the control: the file exists")
            let nulPath = script.path + "\u{0}.scpt"
            #expect(inspector.drawFacts(atPath: nulPath).exists == false)
        }
    }
}
