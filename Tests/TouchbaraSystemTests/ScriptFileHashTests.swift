import CryptoKit
import Foundation
import Testing

@testable import TouchbaraSystem

/// The content hash of a script: SHA-256 in lowercase hexadecimal, read in chunks so that a large file is
/// never held in memory whole. The approval store and the comparison depend on this exact form.
@Suite("The SHA-256 of a script's contents")
struct ScriptFileHashTests {
    /// Input: an empty file. Expected: the SHA-256 of nothing, e3b0c442...b855, as 64 lowercase characters.
    /// Why: the digest format is fixed, because the approval keeps it and the comparison relies on it.
    @Test("an empty file hashes to the SHA-256 of nothing, in lowercase hexadecimal")
    func emptyFileHashes() throws {
        try withTemporaryDirectory { folder in
            let file = folder.appending(path: "empty.sh")
            try Data().write(to: file)
            let digest = try ScriptFileInspector.sha256Hex(of: file)
            #expect(digest == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
            #expect(digest.count == 64 && digest == digest.lowercased(), "64 lowercase characters")
        }
    }

    /// Input: a file holding "abc". Expected: ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad,
    /// the NIST test vector. Why: a known vector proves the digest is SHA-256 and not some other function.
    @Test("a file holding abc hashes to the NIST test vector")
    func abcFileHashes() throws {
        try withTemporaryDirectory { folder in
            let file = folder.appending(path: "abc.sh")
            try Data("abc".utf8).write(to: file)
            let digest = try ScriptFileInspector.sha256Hex(of: file)
            #expect(digest == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        }
    }

    /// Input: a file of 16 MiB plus 7 bytes of a repeating pattern, so that no chunk of up to 16 MiB can read it
    /// whole. Expected: the same digest as hashing all of its bytes in one call. Why: a chunked read must join
    /// its chunks with no gap and no repeat, at the chunk boundaries and at the end of the file.
    @Test("a file larger than one chunk hashes like its whole contents")
    func multiChunkFileHashesLikeTheWholeContents() throws {
        try withTemporaryDirectory { folder in
            let count = 16 * 1024 * 1024 + 7
            let bytes = Data((0..<count).map { UInt8($0 % 251) })
            let file = folder.appending(path: "large.bin")
            try bytes.write(to: file)
            let expected = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
            let digest = try ScriptFileInspector.sha256Hex(of: file)
            #expect(digest == expected)
        }
    }

    /// Input: a path with no file at it. Expected: the digest throws. Why: a file that cannot be read has no
    /// digest, and the press must refuse rather than compare with an empty or stale value (fail closed).
    @Test("a file that cannot be read has no digest, and the hash throws")
    func missingFileHasNoDigest() throws {
        try withTemporaryDirectory { folder in
            let absent = folder.appending(path: "absent.sh")
            #expect(throws: (any Error).self) {
                _ = try ScriptFileInspector.sha256Hex(of: absent)
            }
        }
    }
}
