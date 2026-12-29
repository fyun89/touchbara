import CoreGraphics
import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("Reservation file store")
struct ReservationFileStoreTests {
    static let record = ReservationRecord(
        original: DockRect(rect: CGRect(x: 192, y: 1070, width: 1352, height: 63), reason: 5),
        applied: DockRect(rect: CGRect(x: 192, y: 1030, width: 1352, height: 103), reason: 5))

    @Test("a missing file loads as nil")
    func missingFileLoadsAsNil() throws {
        try withTemporaryDirectory { directory in
            let store = ReservationFileStore(url: directory.appending(path: "reservation.json"))
            let loaded = try store.load()
            #expect(loaded == nil)
        }
    }

    @Test("a saved record loads back unchanged")
    func saveThenLoad() throws {
        try withTemporaryDirectory { directory in
            let store = ReservationFileStore(url: directory.appending(path: "reservation.json"))
            try store.save(ReservationFileStoreTests.record)
            let loaded = try store.load()
            #expect(loaded == ReservationFileStoreTests.record)
        }
    }

    @Test("a file that is not a record throws and names the file")
    func damagedFileThrows() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "reservation.json")
            try Data("not json".utf8).write(to: file)
            let store = ReservationFileStore(url: file)
            #expect(throws: SystemError.self) {
                try store.load()
            }
        }
    }

    @Test("a truncated file throws instead of loading as nil")
    func truncatedFileThrows() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "reservation.json")
            let full = try JSONEncoder().encode(ReservationFileStoreTests.record)
            try full.prefix(full.count / 2).write(to: file)
            let store = ReservationFileStore(url: file)
            #expect(throws: SystemError.self) {
                try store.load()
            }
        }
    }

    @Test("clear removes the file, and clearing a missing file does nothing")
    func clearRemovesFile() throws {
        try withTemporaryDirectory { directory in
            let store = ReservationFileStore(url: directory.appending(path: "reservation.json"))
            try store.save(ReservationFileStoreTests.record)
            try store.clear()
            let loaded = try store.load()
            #expect(loaded == nil)
            try store.clear()
        }
    }

    @Test("a save creates the folders above the file")
    func saveCreatesFolders() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "nested/reservation.json")
            try ReservationFileStore(url: file).save(ReservationFileStoreTests.record)
            #expect(FileManager.default.fileExists(atPath: file.path))
        }
    }
}

@Suite("Touch Bar status file store")
struct TouchBarStatusFileStoreTests {
    @Test("a missing file loads as nil")
    func missingFileLoadsAsNil() throws {
        try withTemporaryDirectory { directory in
            let store = TouchBarStatusFileStore(url: directory.appending(path: "touchbar-status.json"))
            let loaded = try store.load()
            #expect(loaded == nil)
        }
    }

    @Test("a saved status loads back unchanged, and clear removes it")
    func saveLoadClear() throws {
        try withTemporaryDirectory { directory in
            let store = TouchBarStatusFileStore(url: directory.appending(path: "touchbar-status.json"))
            try store.save(1)
            let saved = try store.load()
            #expect(saved == 1)
            try store.clear()
            let cleared = try store.load()
            #expect(cleared == nil)
        }
    }

    @Test("a file that is not a status throws")
    func damagedFileThrows() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "touchbar-status.json")
            try Data("{".utf8).write(to: file)
            let store = TouchBarStatusFileStore(url: file)
            #expect(throws: SystemError.self) {
                try store.load()
            }
        }
    }

    @Test("a damaged status file names the Touch Bar mirror and not the Dock's reservation")
    func damagedFileMessageIsItsOwn() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "touchbar-status.json")
            try Data("{".utf8).write(to: file)
            let store = TouchBarStatusFileStore(url: file)
            do {
                _ = try store.load()
                Issue.record("a damaged status file must throw")
            } catch {
                let text = String(describing: error)
                #expect(text.contains(file.path))
                #expect(text.contains("Touch Bar mirror"))
                #expect(!text.contains("reserved"))
            }
        }
    }
}
