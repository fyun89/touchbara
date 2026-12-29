import Foundation
import Testing
import TouchbaraSystem

/// The picture store's writes into `images/`, the folder beside the config file. Every file is written in a
/// test's temporary folder, and the Trash is a fake.
@Suite("Picture store: writes into images/")
struct PictureStoreWriteTests {
    /// Input: a 16 by 16 PNG written as "button-a-1a2b3c4d.png" to an `images` folder that does not exist yet.
    /// Expected: the folder is made and the file holds the bytes given. Why: a picture is saved as the bytes the
    /// builder made, and its folder is made on the first write, so a new config folder works without setup.
    @Test("a written picture lands in images, which is made when it is missing")
    func writtenPictureLandsInImages() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            let png = try PictureFixture.solidPNG(width: 16, height: 16)
            let store = PictureStore(imagesFolder: images, trasher: FakeFileTrash(trashFolder: folder))
            try store.write(png, named: "button-a-1a2b3c4d.png")
            let written = try Data(contentsOf: images.appending(path: "button-a-1a2b3c4d.png"))
            #expect(written == png)
        }
    }

    /// Input: an `images` folder that is a symbolic link to an `elsewhere` folder, and a PNG to write into it.
    /// Expected: the write throws, and the `elsewhere` folder stays empty. Why: a link named images is never
    /// followed, so no picture can reach a folder the user did not choose for the config.
    @Test("a picture is never written through a folder named images that is a link")
    func pictureIsNeverWrittenThroughALink() throws {
        try withTemporaryDirectory { folder in
            let elsewhere = folder.appending(path: "elsewhere", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            try FileManager.default.createSymbolicLink(at: images, withDestinationURL: elsewhere)
            let png = try PictureFixture.solidPNG(width: 16, height: 16)
            let store = PictureStore(imagesFolder: images, trasher: FakeFileTrash(trashFolder: folder))
            #expect(throws: (any Error).self) {
                try store.write(png, named: "button-a-1a2b3c4d.png")
            }
            let inside = try FileManager.default.contentsOfDirectory(atPath: elsewhere.path)
            #expect(inside.isEmpty, "nothing is written through the link")
        }
    }

    /// Input: the name "../x.png", which leaves `images`, and then a plain name as a control. Expected: the write of
    /// "../x.png" throws and nothing is written beside `images`, while the plain name is written into `images`. Why:
    /// a name that is not plain is never used to write a file, so a picture cannot land outside its folder.
    @Test("a name that leaves images is refused on write, and nothing is written beside the folder")
    func nameThatLeavesImagesIsRefusedOnWrite() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            let png = try PictureFixture.solidPNG(width: 16, height: 16)
            let store = PictureStore(imagesFolder: images, trasher: FakeFileTrash(trashFolder: folder))
            #expect(throws: (any Error).self) {
                try store.write(png, named: "../x.png")
            }
            let beside = folder.appending(path: "x.png").path
            #expect(
                FileManager.default.fileExists(atPath: beside) == false, "nothing is written beside images")
            try store.write(png, named: "button-a-1a2b3c4d.png")
            let plain = images.appending(path: "button-a-1a2b3c4d.png").path
            #expect(FileManager.default.fileExists(atPath: plain), "the control name is written")
        }
    }

    /// Input: a file of the user's own at "button-a-1a2b3c4d.png" in `images`, with other bytes, and a PNG to write
    /// under that name. Expected: the write throws `nameTaken` for the name, and the user's file keeps its bytes.
    /// Why: a save never replaces a file the builder did not write, so the file the user keeps there stays.
    @Test("a different file at the picture's name is never written over")
    func differentFileAtTheNameIsNeverWrittenOver() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            let picture = images.appending(path: "button-a-1a2b3c4d.png")
            let own = Data("a picture of the user's own".utf8)
            try PictureFixture.write(own, to: picture)
            let png = try PictureFixture.solidPNG(width: 16, height: 16)
            let store = PictureStore(imagesFolder: images, trasher: FakeFileTrash(trashFolder: folder))
            do {
                try store.write(png, named: "button-a-1a2b3c4d.png")
                Issue.record("the write must throw, not replace the user's file")
            } catch {
                #expect((error as? PictureStoreError) == .nameTaken("button-a-1a2b3c4d.png"))
            }
            #expect(try Data(contentsOf: picture) == own, "the user's file keeps its bytes")
        }
    }

    /// Input: a symbolic link "button-a-1a2b3c4d.png" in `images` to a file outside it that holds other bytes, and a
    /// PNG to write under that name. Expected: the write throws `nameTaken`, the entry is still a link to that file,
    /// and the file keeps its bytes. Why: a save never replaces or follows a link, so it cannot change a file outside
    /// `images`.
    @Test("a link at the picture's name is never replaced, and the file it points to keeps its bytes")
    func linkAtTheNameIsNeverReplaced() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
            let target = folder.appending(path: "outside.png")
            let own = Data("a picture of the user's own".utf8)
            try PictureFixture.write(own, to: target)
            let link = images.appending(path: "button-a-1a2b3c4d.png")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
            let png = try PictureFixture.solidPNG(width: 16, height: 16)
            let store = PictureStore(imagesFolder: images, trasher: FakeFileTrash(trashFolder: folder))
            do {
                try store.write(png, named: "button-a-1a2b3c4d.png")
                Issue.record("the write must throw, not replace the link")
            } catch {
                #expect((error as? PictureStoreError) == .nameTaken("button-a-1a2b3c4d.png"))
            }
            let destination = try FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            #expect(destination == target.path, "the entry is still a link to the same file")
            #expect(try Data(contentsOf: target) == own, "the file the link points to keeps its bytes")
        }
    }

    /// Input: "button-a-1a2b3c4d.png" already in `images` with the PNG bytes, which are written again. Expected: the
    /// write does not throw, the file is the one written before (the same inode, so no new file replaced it), and it
    /// holds the same bytes. Why: a picture saved twice is written once, so a repeated save leaves the file as it is.
    @Test("a file that already holds the same bytes is left as it is, and nothing is thrown")
    func sameBytesAlreadyThereAreLeftAsTheyAre() throws {
        try withTemporaryDirectory { folder in
            let images = folder.appending(path: "images", directoryHint: .isDirectory)
            let png = try PictureFixture.solidPNG(width: 16, height: 16)
            let picture = images.appending(path: "button-a-1a2b3c4d.png")
            try PictureFixture.write(png, to: picture)
            let inodeBefore = Self.inode(of: picture)
            let store = PictureStore(imagesFolder: images, trasher: FakeFileTrash(trashFolder: folder))
            try store.write(png, named: "button-a-1a2b3c4d.png")
            #expect(Self.inode(of: picture) == inodeBefore, "the file was not replaced by a new one")
            #expect(try Data(contentsOf: picture) == png, "the bytes are unchanged")
        }
    }

    /// The inode number of the file at `url`, which changes when a write replaces the file. Nil when nothing is there.
    private static func inode(of url: URL) -> UInt64? {
        var info = stat()
        guard stat(url.path, &info) == 0 else { return nil }
        return UInt64(info.st_ino)
    }
}
