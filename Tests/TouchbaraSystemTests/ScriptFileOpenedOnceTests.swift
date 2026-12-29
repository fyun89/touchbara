import Foundation
import Testing

@testable import TouchbaraSystem

/// Each read of a script opens the file once. The type, size and time, the first line and the hash all come
/// from that one open file. The open is read-only, never blocks on a FIFO, and never follows a link at the
/// final part of the path.
@Suite("Reading a script opens the file once")
struct ScriptFileOpenedOnceTests {
    /// Input: an executable script, read by a press through an opener that counts its calls and keeps their
    /// flags. Expected: one open, read-only, with the non-blocking and no-follow flags, and the press hashes the
    /// script (control). Why: the checks and the reads must describe one file, a FIFO put in place must not block
    /// the open, and a final link must not be followed.
    @Test("a press opens the script once, read-only, without blocking and without following a final link")
    func pressOpensTheScriptOnce() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\necho hi\n", named: "once.sh", in: folder)
            var opens: [(path: String, flags: Int32)] = []
            let inspector = ScriptFileInspector(opener: { path, flags in
                opens.append((path: path, flags: flags))
                return open(path, flags)
            })
            let pressed = try inspector.pressFacts(atPath: script.path)
            #expect(pressed.contentHash != nil, "the control: the press hashes the script")
            #expect(opens.count == 1, "one open serves the checks, the first line and the hash")
            let flags = opens.first?.flags ?? 0
            #expect(flags & O_ACCMODE == O_RDONLY, "the script is only read")
            #expect(flags & O_NONBLOCK != 0, "a FIFO at the path cannot block the open")
            #expect(flags & O_NOFOLLOW != 0, "a link at the final part of the path is not followed")
        }
    }

    /// Input: an executable script read by a draw through the counting opener. Expected: one open with the same
    /// flags, and no hash (a draw never hashes). Why: the bar draws often, so a draw reads the file once, from the
    /// same kind of open file that a press uses.
    @Test("a draw opens the script once, with the same flags, and reads no hash")
    func drawOpensTheScriptOnce() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\necho hi\n", named: "drawn.sh", in: folder)
            var flagsSeen: [Int32] = []
            let inspector = ScriptFileInspector(opener: { path, flags in
                flagsSeen.append(flags)
                return open(path, flags)
            })
            let drawn = inspector.drawFacts(atPath: script.path)
            #expect(drawn.contentHash == nil, "a draw never hashes")
            #expect(flagsSeen.count == 1, "one open serves the draw")
            let flags = flagsSeen.first ?? 0
            #expect(flags & O_NONBLOCK != 0 && flags & O_NOFOLLOW != 0, "the draw opens with the same flags")
        }
    }

    /// Input: a script whose modification time is set a little under an hour before now, with a fraction of a
    /// second (built from now, so no calendar date ages out). Expected: the draw and the press report the same
    /// modification time as the file system's attributes, exactly. Why: an approval keeps the time as the
    /// attributes give it, so the time read from the open file must equal it, or every approved script would show
    /// as changed. This test also passes on the old reads, by design: it guards the change of where the
    /// time is read.
    @Test("the time read from the open file is the time the attributes report, to the sub-second")
    func openedFileTimeMatchesTheAttributes() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\n", named: "stamped.sh", in: folder)
            try setModified(Date.now.addingTimeInterval(-3_599.375), of: script)
            let attributes = try FileManager.default.attributesOfItem(atPath: script.path)
            let reported = try #require(attributes[.modificationDate] as? Date)
            let inspector = ScriptFileInspector()
            #expect(inspector.drawFacts(atPath: script.path).modificationDate == reported)
            let pressed = try inspector.pressFacts(atPath: script.path)
            #expect(pressed.modificationDate == reported, "the press reads the same time")
        }
    }

    /// Input: an executable script at the path, and an opener that opens a different file with no execute bit, which
    /// is the file the path would name if it were moved between the checks and the read (control: the same script
    /// read through the default opener is executable). Expected: the draw and the press both report the open file as
    /// not executable, and the press hashes nothing. Why: the executable bit must be judged on the file that was
    /// opened, so a path moved after the open cannot make the open file look runnable.
    @Test("the executable bit is judged on the open file, not on the name the path has now")
    func executableBitIsJudgedOnTheOpenFile() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\n", named: "named.sh", in: folder, mode: 0o755)
            let plain = try writeScript("#!/bin/sh\n", named: "plain.sh", in: folder, mode: 0o644)
            #expect(
                ScriptFileInspector().drawFacts(atPath: script.path).isExecutable, "the control: runnable")
            var hashes = 0
            let inspector = ScriptFileInspector(
                hasher: { _ in
                    hashes += 1
                    return "unused"
                },
                opener: { _, flags in open(plain.path, flags) })
            #expect(
                inspector.drawFacts(atPath: script.path).isExecutable == false, "the draw reads the open file"
            )
            let pressed = try inspector.pressFacts(atPath: script.path)
            #expect(pressed.isExecutable == false, "the press reads the open file")
            #expect(hashes == 0, "a file that cannot run is not hashed")
            #expect(pressed.contentHash == nil)
        }
    }

    /// Input: the system shell at /bin/sh, which this user does not own and which carries the other-user execute bit
    /// (control: the draw of a script this user owns and makes executable). Expected: the shell reads as executable,
    /// judged by the bits for other users. Why: a file this user does not own is judged by the bits that apply to
    /// everyone else, not by its owner's bits, and the check must not refuse a shell that runs for everyone.
    @Test("a file this user does not own is executable through the bits for other users")
    func otherUserBitsApplyToAFileThisUserDoesNotOwn() throws {
        try withTemporaryDirectory { folder in
            let owned = try writeScript("#!/bin/sh\n", named: "owned.sh", in: folder)
            #expect(
                ScriptFileInspector().drawFacts(atPath: owned.path).isExecutable,
                "the control: owned and runnable")
            #expect(
                ScriptFileInspector().drawFacts(atPath: "/bin/sh").isExecutable, "the shell runs for everyone"
            )
        }
    }
}
