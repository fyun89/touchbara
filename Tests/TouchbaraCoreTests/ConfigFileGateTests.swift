import Foundation
import Testing

@testable import TouchbaraCore

/// The access gate for config.json. Open passes reads and writes through. Blocked throws the blocked error with the
/// stored menu message, and never reaches the file.
@Suite("The config file access gate")
struct ConfigFileGateTests {
    static let file = URL(fileURLWithPath: "/Support/Touchbara/config.json")
    static let message =
        "Could not set the old config file aside: the new file could not be written: test. "
        + "This run uses the defaults and the file was not changed."

    /// Runs `body` and returns the message of the blocked error it throws. Records an issue and returns nil when `body`
    /// returns, or throws another error.
    static func blockedMessage(_ body: () throws -> Void) -> String? {
        do {
            try body()
            Issue.record("the access returned instead of throwing")
        } catch let blocked as ConfigFileAccessBlocked {
            return blocked.message
        } catch {
            Issue.record("the access threw \(error), not the blocked error")
        }
        return nil
    }

    /// Input: an open gate over a store that holds the file. Expected: the read returns the stored bytes, and the write
    /// reaches the store. Why: an open gate changes nothing for a normal run.
    @Test("an open gate passes a read and a write through to the store")
    func openGatePassesThrough() throws {
        let store = CountingConfigFiles(files: [Self.file: Data("kept".utf8)])
        let gate = GatedConfigFiles(base: store, state: .open)
        #expect(try gate.read(Self.file) == Data("kept".utf8))
        try gate.write(Data("new".utf8), to: Self.file)
        #expect(store.reads == 1)
        #expect(store.writes == 1)
        #expect(store.files[Self.file] == Data("new".utf8))
    }

    /// Input: a blocked gate with a stored message, over a store that holds the file. Expected: the read throws the
    /// blocked error with that message, and the store is never asked. Why: a blocked file is not read again
    /// for the rest of the run.
    @Test("a blocked read throws with the stored message and never reaches the store")
    func blockedReadThrows() {
        let store = CountingConfigFiles(files: [Self.file: Data("kept".utf8)])
        let gate = GatedConfigFiles(base: store, state: .blocked(message: Self.message))
        let thrown = Self.blockedMessage { _ = try gate.read(Self.file) }
        #expect(thrown == Self.message)
        #expect(store.reads == 0)
    }

    /// Input: a blocked gate with a stored message, and a write. Expected: the write throws the blocked error with that
    /// message, and the store is never written. Why: a blocked write must not reach the file either.
    @Test("a blocked write throws with the stored message and never reaches the store")
    func blockedWriteThrows() {
        let store = CountingConfigFiles()
        let gate = GatedConfigFiles(base: store, state: .blocked(message: Self.message))
        let thrown = Self.blockedMessage { try gate.write(Data("new".utf8), to: Self.file) }
        #expect(thrown == Self.message)
        #expect(store.writes == 0)
    }

    /// Input: a blocked gate over a store with no file at the path. Expected: the read throws the blocked error, and
    /// does not return nil. Why: nil means there is no file, so a blocked read that returned nil would let a save
    /// create the file.
    @Test("a blocked read of a missing file throws instead of reporting that there is no file")
    func blockedReadOfMissingFileThrows() {
        let store = CountingConfigFiles()
        let gate = GatedConfigFiles(base: store, state: .blocked(message: Self.message))
        let thrown = Self.blockedMessage { _ = try gate.read(Self.file) }
        #expect(thrown == Self.message)
        #expect(store.reads == 0)
    }
}
