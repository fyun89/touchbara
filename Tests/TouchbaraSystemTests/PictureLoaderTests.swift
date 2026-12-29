import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraSystem

/// The picture loader that the bar and the button sheet read pictures with: a picture is read only from a
/// plain name in `images/`, is refused when it is too large in bytes or in pixels or is not a picture of an
/// allowed type, and is never read through a link.
@Suite("Reading button pictures")
struct PictureLoaderTests {
    /// Input: a 200 by 100 pixel PNG in `images/`. Expected: the loaded picture's longer side is 64 pixels and its
    /// shorter side keeps the ratio, 32 pixels. Why: a picture is scaled to fit 64 by 64 pixels, so the bar
    /// never holds a larger picture than that.
    @Test("a PNG is read as a thumbnail whose longer side is 64 pixels")
    func pngIsReadAsThumbnail() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            try PictureFixtures.writePicture(
                to: images.appending(path: "wide.png"), type: "public.png", width: 200, height: 100)
            let image = try #require(PictureLoader().load(named: "wide.png", in: images))
            #expect(image.width == 64)
            #expect(image.height == 32)
        }
    }

    /// Input: a tall 20 by 200 pixel PNG. Expected: the picture's height is 64 and its width is smaller. Why: the
    /// thumbnail fits the longer side, whichever side that is, and keeps the picture's shape.
    @Test("a tall picture is fitted by its height and keeps its shape")
    func tallPictureKeepsItsShape() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            try PictureFixtures.writePicture(
                to: images.appending(path: "tall.png"), type: "public.png", width: 20, height: 200)
            let image = try #require(PictureLoader().load(named: "tall.png", in: images))
            #expect(image.height == 64)
            #expect(image.width < image.height)
        }
    }

    /// Input: a 40 by 20 pixel PNG, which is smaller than the thumbnail size. Expected: a picture comes back, no larger
    /// than 64 pixels on its longer side. Why: a small picture is read like any other; the limit is an upper bound.
    @Test("a picture smaller than 64 pixels is read and never comes back larger")
    func smallPictureIsReadWithinTheLimit() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            try PictureFixtures.writePicture(
                to: images.appending(path: "small.png"), type: "public.png", width: 40, height: 20)
            let image = try #require(PictureLoader().load(named: "small.png", in: images))
            #expect(max(image.width, image.height) <= 64)
        }
    }

    /// Input: the same picture written as JPEG, TIFF and HEIC. Expected: each one loads, at most 64 pixels on its
    /// longer side. Why: PNG, JPEG, HEIC and TIFF are all allowed, and each of them goes through the same
    /// thumbnail path.
    @Test("JPEG, TIFF and HEIC pictures are read as well")
    func otherAllowedTypesAreRead() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            let kinds = [
                ("photo.jpg", "public.jpeg"), ("scan.tiff", "public.tiff"), ("camera.heic", "public.heic")
            ]
            for (name, type) in kinds {
                try PictureFixtures.writePicture(
                    to: images.appending(path: name), type: type, width: 200, height: 100)
                let image = try #require(PictureLoader().load(named: name, in: images), "\(type) must load")
                #expect(max(image.width, image.height) == 64, "\(type) is fitted to 64 pixels")
            }
        }
    }

    /// Input: a one-page PDF, 200 by 100 points, with a red square over the page, in `images/`. Expected: the first
    /// page is drawn as a picture whose longer side is 64 pixels. Why: a PDF picture is kept, drawn by
    /// Core Graphics at the same small size as the other types.
    @Test("a PDF picture is drawn from its first page at 64 pixels")
    func pdfPictureIsDrawnFromItsFirstPage() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            try PictureFixtures.writePDF(to: images.appending(path: "sheet.pdf"), width: 200, height: 100)
            let image = try #require(PictureLoader().load(named: "sheet.pdf", in: images))
            #expect(image.width == 64)
            #expect(image.height == 32)
        }
    }

    /// Input: a GIF, a plain text file named like a picture, and an SVG. Expected: none of them loads. Why:
    /// only five types are allowed, and the type is read from the file's own bytes, so a renamed file does
    /// not pass.
    @Test("a file of another type, or one that is not a picture at all, is refused")
    func otherTypesAreRefused() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            try PictureFixtures.writePicture(
                to: images.appending(path: "anim.png"), type: "com.compuserve.gif", width: 20, height: 20)
            try Data("not a picture".utf8).write(to: images.appending(path: "note.png"))
            try Data("<svg xmlns=\"http://www.w3.org/2000/svg\"/>".utf8).write(
                to: images.appending(path: "icon.svg"))
            let loader = PictureLoader()
            #expect(loader.load(named: "anim.png", in: images) == nil)
            #expect(loader.load(named: "note.png", in: images) == nil)
            #expect(loader.load(named: "icon.svg", in: images) == nil)
        }
    }

    /// Input: names that are not a plain file name (a path up to the parent folder, a path into a subfolder, a name
    /// with a leading dot, and an empty name). The parent-folder file really exists, and so does the hidden one.
    /// Expected: none of the names loads, so the loader never reads a file outside `images/`. Why: a name
    /// that could leave the folder is refused before anything is opened.
    @Test("a name that is not plain is refused, and its file is never read")
    func notPlainNamesAreRefused() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            try PictureFixtures.writePicture(
                to: folder.appending(path: "outside.png"), type: "public.png", width: 8, height: 8)
            try PictureFixtures.writePicture(
                to: images.appending(path: ".hidden.png"), type: "public.png", width: 8, height: 8)
            let loader = PictureLoader()
            for name in ["../outside.png", "sub/inside.png", ".hidden.png", ""] {
                #expect(loader.load(named: name, in: images) == nil, "\"\(name)\" must be refused")
            }
        }
    }

    /// Input: a good picture named "good.png" and the name "good.png" followed by a NUL byte and more text. Expected:
    /// the name is refused. Why: a system path call reads a name only up to a NUL byte, so without this check the
    /// loader would read "good.png" under a name it was not given.
    @Test("a name with a NUL byte is refused, even when the part before it is a picture")
    func nulByteNamesAreRefused() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            try PictureFixtures.writePicture(
                to: images.appending(path: "good.png"), type: "public.png", width: 8, height: 8)
            let loader = PictureLoader()
            #expect(loader.load(named: "good.png", in: images) != nil, "the control must load")
            #expect(loader.load(named: "good.png\u{0}ignored", in: images) == nil)
        }
    }

    /// Input: a picture in `images/` and a link to it, also in `images/`, named "link.png". Expected: the link is
    /// refused and the picture itself still loads. Why: a link is never followed, so a picture cannot be drawn from a
    /// file the user did not put in `images/`.
    @Test("a link to a picture is not followed")
    func symbolicLinkIsNotFollowed() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            let real = images.appending(path: "real.png")
            try PictureFixtures.writePicture(to: real, type: "public.png", width: 8, height: 8)
            try FileManager.default.createSymbolicLink(
                at: images.appending(path: "link.png"), withDestinationURL: real)
            let loader = PictureLoader()
            #expect(loader.load(named: "real.png", in: images) != nil, "the control must load")
            #expect(loader.load(named: "link.png", in: images) == nil)
        }
    }

    /// Input: an `images` folder that is a link to another folder, which holds a picture. Expected: the picture is
    /// not read through the link. A real `images` folder with a picture in it still loads. Why: `images/` itself must
    /// not be a link, since its name is the only thing that says where pictures come from.
    @Test("an images folder that is a link is not followed")
    func linkedImagesFolderIsNotFollowed() throws {
        try withTemporaryDirectory { folder in
            let elsewhere = folder.appending(path: "elsewhere", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
            try PictureFixtures.writePicture(
                to: elsewhere.appending(path: "pic.png"), type: "public.png", width: 8, height: 8)
            let linked = folder.appending(path: "images", directoryHint: .isDirectory)
            try FileManager.default.createSymbolicLink(at: linked, withDestinationURL: elsewhere)
            let loader = PictureLoader()
            #expect(loader.load(named: "pic.png", in: linked) == nil)
            let real = try PictureFixtures.makeImagesFolder(
                in: folder.appending(path: "real", directoryHint: .isDirectory))
            try PictureFixtures.writePicture(
                to: real.appending(path: "pic.png"), type: "public.png", width: 8, height: 8)
            #expect(loader.load(named: "pic.png", in: real) != nil, "the control must load")
        }
    }

    /// Input: a named pipe (FIFO) called "pipe.png" in `images/`, with no writer. Expected: the call returns nil at
    /// once and does not wait for a writer. Why: a pipe that waits for data would stall the bar's drawing, so the
    /// loader opens without blocking and refuses anything that is not a regular file.
    @Test("a named pipe is refused at once, without waiting for a writer")
    func namedPipeIsRefusedAtOnce() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            let pipe = images.appending(path: "pipe.png").path
            try #require(mkfifo(pipe, 0o644) == 0, "the fixture pipe must be made")
            #expect(PictureLoader().load(named: "pipe.png", in: images) == nil)
        }
    }

    /// Input: a folder named "dir.png" inside `images/`. Expected: nil. Why: only a regular file is a picture, so a
    /// folder with a picture's name is refused like any other non-file.
    @Test("a folder with a picture's name is refused")
    func folderIsRefused() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            try FileManager.default.createDirectory(
                at: images.appending(path: "dir.png", directoryHint: .isDirectory),
                withIntermediateDirectories: true)
            #expect(PictureLoader().load(named: "dir.png", in: images) == nil)
        }
    }

    /// Input: a plain name with no file behind it. Expected: nil, with no error. Why: a missing picture is a state the
    /// bar draws, so it must come back as a plain nil.
    @Test("a missing picture is nil")
    func missingPictureIsNil() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            #expect(PictureLoader().load(named: "none.png", in: images) == nil)
        }
    }

    /// Input: a PNG of N bytes, read with a byte limit of N and then of N minus one. Expected: the file at exactly the
    /// limit loads, and one byte more than the limit does not. Why: the boundary is tested with the limit
    /// set to the file's own size.
    @Test("a file exactly at the byte limit is read, and one byte over it is refused")
    func byteLimitBoundary() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            let bytes = try PictureFixtures.writePicture(
                to: images.appending(path: "edge.png"), type: "public.png", width: 20, height: 20)
            #expect(PictureLoader(maximumBytes: bytes.count).load(named: "edge.png", in: images) != nil)
            #expect(PictureLoader(maximumBytes: bytes.count - 1).load(named: "edge.png", in: images) == nil)
        }
    }

    /// Input: the byte limit the loader uses by default. Expected: 2 MB, which is 2,097,152 bytes. Why: one
    /// limit is used for every picture a user picks or the bar reads, and the figure is written here once.
    @Test("the byte limit is 2 MB")
    func byteLimitIsTwoMegabytes() {
        #expect(PictureLoader.byteLimit == 2_097_152)
    }

    /// Input: a 20 by 20 pixel PNG, which is 400 pixels, read with a pixel limit of 399 and then of 400. Expected: the
    /// limit of 399 refuses it and the limit of 400 reads it. Why: the size is read from the file before
    /// decoding, so a picture over the limit is never decoded at all.
    @Test("a picture over the pixel limit is refused before it is decoded")
    func pixelLimitBoundary() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            try PictureFixtures.writePicture(
                to: images.appending(path: "square.png"), type: "public.png", width: 20, height: 20)
            #expect(PictureLoader(maximumPixels: 399).load(named: "square.png", in: images) == nil)
            #expect(PictureLoader(maximumPixels: 400).load(named: "square.png", in: images) != nil)
        }
    }

    /// Input: a one-page PDF 20 by 20 points, read with a pixel limit of 399 and then of 400. Expected: refused at
    /// 399 and read at 400. Why: a PDF goes through the same size limits as a raster picture, and its
    /// pixels are counted in points, one point for one pixel.
    @Test("a PDF page over the pixel limit is refused, as a picture of that many pixels would be")
    func pdfPixelLimitBoundary() throws {
        try withTemporaryDirectory { folder in
            let images = try PictureFixtures.makeImagesFolder(in: folder)
            try PictureFixtures.writePDF(to: images.appending(path: "square.pdf"), width: 20, height: 20)
            #expect(PictureLoader(maximumPixels: 399).load(named: "square.pdf", in: images) == nil)
            #expect(PictureLoader(maximumPixels: 400).load(named: "square.pdf", in: images) != nil)
        }
    }

    /// Input: the pixel limit and the thumbnail side the loader uses by default. Expected: 25 megapixels and 64 pixels.
    /// Why: the pixel limit and the thumbnail side are the loader's own, and a picture must pass both.
    @Test("the pixel limit is 25 megapixels and the thumbnail side is 64 pixels")
    func defaultLimits() {
        #expect(PictureLoader.pixelLimit == 25_000_000)
        #expect(PictureLoader.thumbnailSide == 64)
    }

    /// Input: a picture picked from anywhere, a PNG in a temporary folder, and the same picture through a link.
    /// Expected: the picture loads from its own file; the link is refused. Why: the picker reads the file the user
    /// chose with the same limits, and a link is never followed there either.
    @Test("a picked file is read with the same limits, and a link to it is refused")
    func pickedFileIsReadWithTheSameRules() throws {
        try withTemporaryDirectory { folder in
            let picked = folder.appending(path: "picked.png")
            try PictureFixtures.writePicture(to: picked, type: "public.png", width: 30, height: 30)
            let link = folder.appending(path: "picked-link.png")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: picked)
            let loader = PictureLoader()
            #expect(loader.load(fileAt: picked) != nil)
            #expect(loader.load(fileAt: link) == nil)
        }
    }

    /// Input: bytes that are not a picture, empty bytes, and a PDF header followed by no page. Expected: nil for each.
    /// Why: the decoder answers nil for anything it cannot read, so a broken file is never drawn half way.
    @Test("bytes that are not a picture decode to nil")
    func badBytesDecodeToNil() {
        let loader = PictureLoader()
        #expect(loader.decode(Data("hello".utf8)) == nil)
        #expect(loader.decode(Data()) == nil)
        #expect(loader.decode(Data("%PDF-1.4\nnot a real document".utf8)) == nil)
    }

    /// Input: a picture name in an images folder that does not exist. Expected: nil, and no error. Why: a
    /// config with no pictures has no images folder, which is not a fault: the button keeps its title.
    @Test("a picture in an images folder that does not exist is nil")
    func missingFolderIsNil() throws {
        try withTemporaryDirectory { folder in
            let missing = folder.appending(path: "images", directoryHint: .isDirectory)
            #expect(PictureLoader().load(named: "pic.png", in: missing) == nil)
        }
    }

    /// Input: a web address, which is no file on this Mac. Expected: nil. Why: the bar and the picker read
    /// only files, so an address is refused before any path is taken from it.
    @Test("an address that is not a file is refused")
    func webAddressIsRefused() throws {
        let address = try #require(URL(string: "https://example.com/pic.png"))
        #expect(PictureLoader().load(fileAt: address) == nil)
    }
}
