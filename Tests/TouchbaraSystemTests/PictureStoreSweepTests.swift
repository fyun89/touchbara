import Foundation
import Testing
import TouchbaraSystem

/// The picture sweep of a save: a picture file that the loaded config named and the saved one does not name
/// goes to the Trash. It does so only when its name is the Touchbara name of the item that named it, it is a
/// regular file, and `images` is a real folder. Every test runs in a temporary folder with a fake Trash, so
/// nothing reaches the user's Trash or a file outside the test's folder.
@Suite("Picture store: the sweep moves only Touchbara pictures to the Trash")
struct PictureStoreSweepTests {
    /// The stale picture of the item "button-a" in these tests, in the Touchbara form for that item.
    private static let staleOfA = "button-a-1a2b3c4d.png"
    /// The stale picture of the item "button-c", in the Touchbara form for that item, which every test removes as a
    /// control so the sweep is shown to run.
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

    /// Input: the picture "button-a-1a2b3c4d.png" that the loaded config named for "button-a", which the saved config
    /// no longer names, and nothing kept. Expected: the Trash is asked for that file, the file leaves `images` and is
    /// in the fake trash folder. Why: a picture the saved config drops goes to the Trash, not to an unlink, so the
    /// user can take it back.
    @Test("a stale picture of its own item goes to the Trash, and is moved rather than unlinked")
    func stalePictureGoesToTheTrash() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            try Self.putPicture(Self.staleOfA, in: images)
            let trash = FakeFileTrash(trashFolder: folder.appending(path: "fake-trash"))
            let store = PictureStore(imagesFolder: images, trasher: trash)
            try store.sweep([(itemID: "button-a", fileName: Self.staleOfA)], keeping: [])
            #expect(trash.trashed.map(\.lastPathComponent) == [Self.staleOfA])
            #expect(Self.names(in: images).isEmpty, "the file has left images")
            #expect(trash.trashContents.count == 1, "the file is in the fake Trash, not unlinked")
        }
    }

    /// Input: two stale pictures, "button-a-1a2b3c4d.png" kept because the saved config still names it, and
    /// "button-c-5e6f7a8b.png", not kept. Expected: only the second is trashed. Why: a picture another item still
    /// names is never removed, even when the item that first named it is gone.
    @Test("a picture that a saved item still names stays, while another stale one goes")
    func pictureStillNamedBySavedConfigStays() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            try Self.putPicture(Self.staleOfA, in: images)
            try Self.putPicture(Self.staleOfC, in: images)
            let trash = FakeFileTrash(trashFolder: folder.appending(path: "fake-trash"))
            let store = PictureStore(imagesFolder: images, trasher: trash)
            let candidates = [
                (itemID: "button-a", fileName: Self.staleOfA), (itemID: "button-c", fileName: Self.staleOfC)
            ]
            try store.sweep(candidates, keeping: [Self.staleOfA])
            #expect(trash.trashed.map(\.lastPathComponent) == [Self.staleOfC], "only the control is trashed")
            #expect(Self.names(in: images) == [Self.staleOfA], "the picture the saved config names stays")
        }
    }

    /// Input: a hand-named file "holiday.png" that the loaded config named for "button-a", and the control stale
    /// picture of "button-c". Expected: only the control is trashed, and "holiday.png" stays. Why: a file the user
    /// put in `images` by hand is never one Touchbara wrote, so it is never removed, even when its button is gone.
    @Test("a hand-named file is never trashed, even when its button is gone")
    func handNamedFileIsNeverTrashed() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            try Self.putPicture("holiday.png", in: images)
            try Self.putPicture(Self.staleOfC, in: images)
            let trash = FakeFileTrash(trashFolder: folder.appending(path: "fake-trash"))
            let store = PictureStore(imagesFolder: images, trasher: trash)
            let candidates = [
                (itemID: "button-a", fileName: "holiday.png"), (itemID: "button-c", fileName: Self.staleOfC)
            ]
            try store.sweep(candidates, keeping: [])
            #expect(trash.trashed.map(\.lastPathComponent) == [Self.staleOfC], "only the control is trashed")
            #expect(Self.names(in: images) == ["holiday.png"], "the hand-named file stays")
        }
    }

    /// Input: a name in the Touchbara form of another item, "button-b-1a2b3c4d.png", which the loaded config named
    /// for "button-a", and the control stale picture of "button-c". Expected: only the control is trashed. Why: a
    /// name is the Touchbara name of one item only, so the item that named a different item's file cannot remove it.
    @Test("a Touchbara name of another item is never trashed by this item's stale entry")
    func touchbaraNameOfAnotherItemIsNeverTrashed() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            try Self.putPicture("button-b-1a2b3c4d.png", in: images)
            try Self.putPicture(Self.staleOfC, in: images)
            let trash = FakeFileTrash(trashFolder: folder.appending(path: "fake-trash"))
            let store = PictureStore(imagesFolder: images, trasher: trash)
            let candidates = [
                (itemID: "button-a", fileName: "button-b-1a2b3c4d.png"),
                (itemID: "button-c", fileName: Self.staleOfC)
            ]
            try store.sweep(candidates, keeping: [])
            #expect(trash.trashed.map(\.lastPathComponent) == [Self.staleOfC], "only the control is trashed")
            #expect(Self.names(in: images) == ["button-b-1a2b3c4d.png"], "the other item's file stays")
        }
    }

    /// Input: a name that leaves `images`, "../x.png", named for "button-a", where a real file "x.png" sits beside
    /// `images`, and the control stale picture of "button-c". Expected: only the control is trashed, and "x.png" stays
    /// where it is. Why: a name that is not plain is never read or removed, so no file outside `images` is touched.
    @Test("a name that leaves images is never trashed")
    func nameThatLeavesImagesIsNeverTrashed() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            let beside = folder.appending(path: "x.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 16, height: 16), to: beside)
            try Self.putPicture(Self.staleOfC, in: images)
            let trash = FakeFileTrash(trashFolder: folder.appending(path: "fake-trash"))
            let store = PictureStore(imagesFolder: images, trasher: trash)
            let candidates = [
                (itemID: "button-a", fileName: "../x.png"), (itemID: "button-c", fileName: Self.staleOfC)
            ]
            try store.sweep(candidates, keeping: [])
            #expect(trash.trashed.map(\.lastPathComponent) == [Self.staleOfC], "only the control is trashed")
            #expect(FileManager.default.fileExists(atPath: beside.path), "the file beside images stays")
        }
    }

    /// Input: "button-a-1a2b3c4d.png" inside `images` as a symbolic link to a real picture outside `images`, named
    /// for "button-a" and not kept, and the control stale picture of "button-c". Expected: only the control is trashed,
    /// the link is still a link, and the picture it points to is untouched. Why: a link is never followed or removed
    /// by the sweep, so a link to a file of the user's cannot cost them that file.
    @Test("a symbolic link in images is never trashed or followed")
    func symbolicLinkInImagesIsNeverTrashed() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
            let target = folder.appending(path: "outside.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 16, height: 16), to: target)
            let link = images.appending(path: Self.staleOfA)
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
            try Self.putPicture(Self.staleOfC, in: images)
            let trash = FakeFileTrash(trashFolder: folder.appending(path: "fake-trash"))
            let store = PictureStore(imagesFolder: images, trasher: trash)
            let candidates = [
                (itemID: "button-a", fileName: Self.staleOfA), (itemID: "button-c", fileName: Self.staleOfC)
            ]
            try store.sweep(candidates, keeping: [])
            #expect(trash.trashed.map(\.lastPathComponent) == [Self.staleOfC], "only the control is trashed")
            let destination = try FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            #expect(destination == target.path, "the link is still in place")
            #expect(FileManager.default.fileExists(atPath: target.path), "the picture it points to stays")
        }
    }

    /// Input: an `images` folder that is itself a symbolic link to `elsewhere`, which holds
    /// "button-a-1a2b3c4d.png", named for "button-a" and not kept, and then a real `own-images` folder with the
    /// control stale picture of "button-c". Expected: the sweep through the link trashes nothing and leaves the
    /// picture in `elsewhere`; the sweep through the real folder trashes the control. Why: a folder named images
    /// that is a link is never swept, so the pictures of another folder are never removed.
    @Test("an images folder that is itself a link is never swept")
    func linkedImagesFolderIsNeverSwept() throws {
        try withTemporaryDirectory { folder in
            let elsewhere = folder.appending(path: "elsewhere", directoryHint: .isDirectory)
            try Self.putPicture(Self.staleOfA, in: elsewhere)
            let linked = folder.appending(path: "images", directoryHint: .isDirectory)
            try FileManager.default.createSymbolicLink(at: linked, withDestinationURL: elsewhere)
            let trash = FakeFileTrash(trashFolder: folder.appending(path: "fake-trash"))
            let linkedStore = PictureStore(imagesFolder: linked, trasher: trash)
            try linkedStore.sweep([(itemID: "button-a", fileName: Self.staleOfA)], keeping: [])
            #expect(trash.trashed.isEmpty, "nothing is trashed through a linked images folder")
            #expect(Self.names(in: elsewhere) == [Self.staleOfA], "the picture beside the link stays")

            let own = folder.appending(path: "own-images", directoryHint: .isDirectory)
            try Self.putPicture(Self.staleOfC, in: own)
            let ownStore = PictureStore(imagesFolder: own, trasher: trash)
            try ownStore.sweep([(itemID: "button-c", fileName: Self.staleOfC)], keeping: [])
            #expect(trash.trashed.map(\.lastPathComponent) == [Self.staleOfC], "the real folder is swept")
        }
    }
}
