import Foundation
import Testing
import TouchbaraSystem

/// The picture store refuses a name that is not a plain file name, and a name with a NUL byte, both when it writes and
/// when it sweeps. A name with `/` or `..` leaves `images`, and the system reads a path only up to its first NUL byte,
/// so either could reach a file other than the one the name shows. The picture loader already refuses such a name
/// (PictureLoader.swift), and the store refuses it the same way. Every file is written in a test's temporary folder,
/// and the Trash is a fake.
@Suite("Picture store: a name that is not plain or has a NUL byte is never written or trashed")
struct PictureStoreNameGuardTests {
    /// The stale picture of the item "button-c", in the Touchbara form for that item. Each sweep test removes it as a
    /// control, so the sweep is shown to run.
    private static let staleOfC = "button-c-5e6f7a8b.png"

    /// Writes a 16 by 16 PNG as `name` in `images`, which is made when it is missing.
    private static func putPicture(_ name: String, in images: URL) throws {
        let png = try PictureFixture.solidPNG(width: 16, height: 16)
        try PictureFixture.write(png, to: images.appending(path: name))
    }

    /// The names of the files in `folder`, sorted, or none when the folder does not exist.
    private static func names(in folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    }

    /// Input: the name "button-a", a NUL byte, then "-1a2b3c4d.png", and a 16 by 16 PNG. Expected: the write throws
    /// `PictureStoreError.invalidName` with that name, and the `images` folder holds no file at all. Why: the name is
    /// not one the store may write, and nothing is written under the part of it before the NUL byte.
    @Test("a name with a NUL byte is refused on write, and nothing is written")
    func nulNameIsRefusedOnWrite() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            let png = try PictureFixture.solidPNG(width: 16, height: 16)
            let store = PictureStore(imagesFolder: images, trasher: FakeFileTrash(trashFolder: folder))
            let name = "button-a\u{0}-1a2b3c4d.png"
            do {
                try store.write(png, named: name)
                Issue.record("a name with a NUL byte must not be written")
            } catch PictureStoreError.invalidName(let refused) {
                #expect(refused == name, "the error names the refused name")
            }
            let entries = (try? FileManager.default.contentsOfDirectory(atPath: images.path)) ?? []
            #expect(entries.isEmpty, "nothing is written under the part of the name before the NUL byte")
        }
    }

    /// Input: "x-1a2b3c4d.png" beside `images`, named as the Touchbara name of the item "../x" through `..`, and the
    /// control stale picture of "button-c", not kept. Expected: only the control is trashed, and the file beside
    /// `images` stays where it is. Why: a name that is not plain can leave `images`, so the sweep never moves it, even
    /// when the name has the Touchbara form of its item.
    @Test("a Touchbara-form name that leaves images through .. is never trashed")
    func touchbaraFormNameThatLeavesImagesIsNeverTrashed() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            let beside = folder.appending(path: "x-1a2b3c4d.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 16, height: 16), to: beside)
            try Self.putPicture(Self.staleOfC, in: images)
            let trash = FakeFileTrash(trashFolder: folder.appending(path: "fake-trash"))
            let store = PictureStore(imagesFolder: images, trasher: trash)
            let candidates = [
                (itemID: "../x", fileName: "../x-1a2b3c4d.png"), (itemID: "button-c", fileName: Self.staleOfC)
            ]
            try store.sweep(candidates, keeping: [])
            #expect(trash.trashed.map(\.lastPathComponent) == [Self.staleOfC], "only the control is trashed")
            #expect(FileManager.default.fileExists(atPath: beside.path), "the file beside images stays")
        }
    }

    /// Input: a name with a NUL byte in it, "a", NUL, "b-1a2b3c4d.png", named for the item "a", NUL, "b". A hand-named
    /// file "a" sits in `images`, which the system reaches when it reads the name only up to its NUL byte, and the
    /// control stale picture of "button-c", not kept. Expected: only the control is trashed, and the file "a" stays.
    /// Why: a name with a NUL byte is never one the sweep may move, so no file is removed through a path cut short.
    @Test("a name with a NUL byte is never trashed, even when a file sits at its cut-off path")
    func nulNameIsNeverTrashed() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            try Self.putPicture("a", in: images)
            try Self.putPicture(Self.staleOfC, in: images)
            let trash = FakeFileTrash(trashFolder: folder.appending(path: "fake-trash"))
            let store = PictureStore(imagesFolder: images, trasher: trash)
            let candidates = [
                (itemID: "a\u{0}b", fileName: "a\u{0}b-1a2b3c4d.png"),
                (itemID: "button-c", fileName: Self.staleOfC)
            ]
            try store.sweep(candidates, keeping: [])
            #expect(trash.trashed.map(\.lastPathComponent) == [Self.staleOfC], "only the control is trashed")
            #expect(Self.names(in: images) == ["a"], "the file at the cut-off path stays")
        }
    }
}
