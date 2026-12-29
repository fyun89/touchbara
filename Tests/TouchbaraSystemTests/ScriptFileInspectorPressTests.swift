import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The digest a counting hasher returns in these tests. The tests check how often it is called and what the
/// facts carry, not the hash itself.
private let fixedDigest = String(repeating: "c", count: 64)

/// The SHA-256 of the three bytes "abc" (the NIST test vector).
private let abcDigest = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"

/// What a press reads: the hash of the contents, read only for a script
/// within the cap, and never by a draw. A press that cannot read its file refuses; it never passes with no hash.
@Suite("Press-time facts of a script file")
struct ScriptFileInspectorPressTests {
    /// Input: a script whose contents are "abc". Expected: the press reports a size of three and the SHA-256
    /// of "abc". Why: the hash is the one the approval keeps, so it must be the standard SHA-256 of the contents.
    @Test("a press reports the size and the SHA-256 of the contents")
    func pressHashesTheContents() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("abc", named: "abc.sh", in: folder)
            let pressed = try ScriptFileInspector().pressFacts(atPath: script.path)
            #expect(pressed.size == 3)
            #expect(pressed.contentHash == abcDigest)
        }
    }

    /// Input: a script read by a draw, then by a press, with a counting hasher. Expected: the draw never calls
    /// the hasher and reports no hash; the press calls it once and reports the digest. Why: the bar draws often,
    /// so hashing belongs to a press and to Add or OK only.
    @Test("the draw never calls the hasher, and the press calls it once")
    func drawNeverHashesAndPressHashesOnce() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\n", named: "deploy.sh", in: folder)
            var calls = 0
            let inspector = ScriptFileInspector { _ in
                calls += 1
                return fixedDigest
            }
            let drawn = inspector.drawFacts(atPath: script.path)
            #expect(calls == 0, "a draw must not hash")
            #expect(drawn.contentHash == nil)
            let pressed = try inspector.pressFacts(atPath: script.path)
            #expect(calls == 1, "a press hashes once")
            #expect(pressed.contentHash == fixedDigest)
        }
    }

    /// Input: an executable file of exactly the cap, read by a press, with a counting hasher that does not read
    /// it. Expected: one call, and the digest reported. Why: the cap is inclusive, so a script of exactly 50 MB
    /// is checked by its hash.
    @Test("a file exactly at the cap is hashed")
    func fileAtTheCapIsHashed() throws {
        try withTemporaryDirectory { folder in
            var calls = 0
            let inspector = ScriptFileInspector { _ in
                calls += 1
                return fixedDigest
            }
            let file = folder.appending(path: "at-cap.sh")
            try makeSparseFile(at: file, size: ScriptRule.maximumCheckedSize)
            try setPermissions(0o755, of: file)
            let pressed = try inspector.pressFacts(atPath: file.path)
            #expect(calls == 1, "a file of exactly the cap is hashed")
            #expect(pressed.contentHash == fixedDigest)
        }
    }

    /// Input: an executable sparse file one byte over the cap, read by a press, with a counting hasher. Expected:
    /// the size is the cap plus one, the hasher is never called and no hash is reported. Why: a script over the
    /// cap is never read for its contents, so it is refused as too large.
    @Test("a file one byte over the cap is never hashed")
    func fileOverTheCapIsNeverHashed() throws {
        try withTemporaryDirectory { folder in
            var calls = 0
            let inspector = ScriptFileInspector { _ in
                calls += 1
                return fixedDigest
            }
            let file = folder.appending(path: "over-cap.sh")
            let over = ScriptRule.maximumCheckedSize + 1
            try makeSparseFile(at: file, size: over)
            try setPermissions(0o755, of: file)
            let pressed = try inspector.pressFacts(atPath: file.path)
            #expect(pressed.size == over, "the size is still read")
            #expect(calls == 0, "a file over the cap is never read for its contents")
            #expect(pressed.contentHash == nil)
        }
    }

    /// Input: a press on a path with no file, with a counting hasher (expected: no call), then a press on an
    /// existing script (control: one call). Expected: the missing path reports no file and no hash. Why: there
    /// is nothing to hash for a missing file, and a press must not pass on a hash it did not compute.
    @Test("a missing file is never hashed")
    func missingFileIsNeverHashed() throws {
        try withTemporaryDirectory { folder in
            var calls = 0
            let inspector = ScriptFileInspector { _ in
                calls += 1
                return fixedDigest
            }
            let pressed = try inspector.pressFacts(atPath: folder.appending(path: "gone.sh").path)
            #expect(pressed.exists == false)
            #expect(calls == 0, "nothing is hashed for a missing file")
            let present = try writeScript("#!/bin/sh\n", named: "here.sh", in: folder)
            _ = try inspector.pressFacts(atPath: present.path)
            #expect(calls == 1, "the control: a present file is hashed once")
        }
    }

    /// Input: a script that is not executable (mode 0o644), read by a press, with a counting hasher. Expected: the file
    /// exists, the hasher is never called and no hash is reported. Why: a file that cannot run is refused as not
    /// executable, so its contents are not read for a hash at all.
    @Test("a press on a file that is not executable does not hash it")
    func notExecutableIsNotHashed() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\n", named: "plain.sh", in: folder, mode: 0o644)
            var calls = 0
            let inspector = ScriptFileInspector { _ in
                calls += 1
                return fixedDigest
            }
            let pressed = try inspector.pressFacts(atPath: script.path)
            #expect(pressed.exists)
            #expect(calls == 0, "a file that cannot run is not hashed")
            #expect(pressed.contentHash == nil)
        }
    }

    /// Input: a script with mode 0o311, which its owner can run and write but not read (control: a draw of the
    /// same file). Expected: the draw sees the file as existing and executable, and the press throws. Why: a
    /// press that cannot read the contents must refuse. It must never pass with no hash (fail closed).
    @Test("a script that cannot be read refuses the press")
    func unreadableScriptRefusesThePress() throws {
        try withTemporaryDirectory { folder in
            let script = try writeScript("#!/bin/sh\n", named: "locked.sh", in: folder, mode: 0o311)
            let inspector = ScriptFileInspector()
            let drawn = inspector.drawFacts(atPath: script.path)
            #expect(drawn.exists && drawn.isExecutable, "the control: the draw still sees the file")
            #expect(throws: (any Error).self) {
                _ = try inspector.pressFacts(atPath: script.path)
            }
        }
    }
}
