import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The hash of a script stops at the cap. A file larger than the cap is refused, and the read never goes past
/// one byte over the cap, so a file that grows while it is read cannot make the hash read without end.
@Suite("Hashing a script stops at the cap")
struct ScriptFileHashCapTests {
    /// Input: a sparse file of exactly the cap (control), then a sparse file one byte over it. Expected: hashing the
    /// file of exactly the cap returns a digest, and hashing the file one byte over throws. Why: the cap is
    /// inclusive, and a file over it must never be read to its end for a hash.
    @Test("a file one byte over the cap throws, and a file of exactly the cap hashes")
    func hashStopsAtTheCap() throws {
        try withTemporaryDirectory { folder in
            let exact = folder.appending(path: "exact.bin")
            try makeSparseFile(at: exact, size: ScriptRule.maximumCheckedSize)
            let digest = try ScriptFileInspector.sha256Hex(of: exact)
            #expect(digest.count == 64, "the control: a file of exactly the cap hashes")
            let over = folder.appending(path: "over.bin")
            try makeSparseFile(at: over, size: ScriptRule.maximumCheckedSize + 1)
            #expect(throws: (any Error).self) {
                _ = try ScriptFileInspector.sha256Hex(of: over)
            }
        }
    }
}
