import Foundation
import Testing
import TouchbaraCore
import TouchbaraSystem

/// Picking a picture in the Settings > Functions draft: the picture is read by the loader the bar uses, kept
/// in memory under the Touchbara name of its item, and refused with the picture note when the builder may not
/// take it. Nothing is written into `images` until Save.
@Suite("Functions draft: picking a picture")
struct FunctionsDraftPictureImportTests {
    /// Input: a 16 by 16 PNG as a control, then a PNG of exactly 2,097,152 bytes, the largest file the rule
    /// takes. Expected: the draft takes the control and returns a Touchbara name for the item, and it takes
    /// the exact-size file too. `images` is still not made. Why: 2 MB exactly is inside the limit, and a
    /// picked picture waits in memory until Save writes it.
    @Test("a picture of exactly 2 MB is taken, and nothing is written until Save")
    func pictureOfExactlyTwoMegabytesIsTaken() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            let small = folder.appending(path: "picked/small.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 16, height: 16), to: small)
            #expect(tab.draft.importPicture(fileAt: small, forItem: "button-deploy") != nil, "the control")
            let edge = folder.appending(path: "picked/edge.png")
            try PictureFixture.write(try PictureFixture.pngOfExactSize(PictureLoader.byteLimit), to: edge)
            let name = try #require(tab.draft.importPicture(fileAt: edge, forItem: "button-deploy"))
            #expect(PictureFileName.isTouchbaraName(name, forItem: "button-deploy"))
            let imagesExist = FileManager.default.fileExists(atPath: tab.imagesURL.path)
            #expect(imagesExist == false, "nothing is written before Save")
        }
    }

    /// Input: a 16 by 16 PNG as a control, then a PNG one byte over 2 MB. Expected: the control is taken, and
    /// the larger file is refused with the picture note, returning no name. Why: the limit is a hard edge,
    /// and the user is told what the tab accepts.
    @Test("a picture one byte over 2 MB is refused with the picture note")
    func pictureOneByteOverTwoMegabytesIsRefused() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            let small = folder.appending(path: "picked/small.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 16, height: 16), to: small)
            #expect(tab.draft.importPicture(fileAt: small, forItem: "button-deploy") != nil, "the control")
            let big = folder.appending(path: "picked/big.png")
            try PictureFixture.write(try PictureFixture.pngOfExactSize(PictureLoader.byteLimit + 1), to: big)
            #expect(tab.draft.importPicture(fileAt: big, forItem: "button-deploy") == nil)
            #expect(tab.draft.message == PictureTabs.pictureNote)
        }
    }

    /// Input: a 16 by 16 PNG as a control, then an SVG drawing. Expected: the control is taken, and the
    /// drawing is refused with the picture note. Why: SVG is not one of the picture types the builder takes,
    /// so a drawing is never read as a picture.
    @Test("an SVG drawing is refused with the picture note")
    func svgDrawingIsRefused() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            let small = folder.appending(path: "picked/small.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 16, height: 16), to: small)
            #expect(tab.draft.importPicture(fileAt: small, forItem: "button-deploy") != nil, "the control")
            let drawing = folder.appending(path: "picked/icon.svg")
            try PictureFixture.write(PictureFixture.svgBytes, to: drawing)
            #expect(tab.draft.importPicture(fileAt: drawing, forItem: "button-deploy") == nil)
            #expect(tab.draft.message == PictureTabs.pictureNote)
        }
    }

    /// Input: a 16 by 16 PNG as a control, then a grey PNG of 5001 by 5001 pixels, which is 25,010,001 pixels
    /// and a file of a few kilobytes. Expected: the control is taken, and the large picture is refused with a
    /// message of its own. Why: the pixel limit counts the pixels before any is decoded, so a small file of a
    /// huge picture is refused too.
    @Test("a picture over 25 megapixels is refused, though its file is small")
    func pictureOverTwentyFiveMegapixelsIsRefused() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            let small = folder.appending(path: "picked/small.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 16, height: 16), to: small)
            #expect(tab.draft.importPicture(fileAt: small, forItem: "button-deploy") != nil, "the control")
            let huge = folder.appending(path: "picked/huge.png")
            try PictureFixture.write(try PictureFixture.solidGrayPNG(width: 5001, height: 5001), to: huge)
            #expect(tab.draft.importPicture(fileAt: huge, forItem: "button-deploy") == nil)
            #expect(tab.draft.message != nil, "a refusal says why")
        }
    }

    /// Input: a one-page PDF of 64 by 48 points. Expected: the draft takes it under the Touchbara name of
    /// its item. Why: a PDF is one of the allowed types, and its first page is the picture the bar draws.
    @Test("a PDF picture is taken under the Touchbara name of its item")
    func pdfPictureIsTaken() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            let document = folder.appending(path: "picked/sheet.pdf")
            try FileManager.default.createDirectory(
                at: document.deletingLastPathComponent(), withIntermediateDirectories: true)
            try PictureFixtures.writePDF(to: document, width: 64, height: 48)
            let name = try #require(tab.draft.importPicture(fileAt: document, forItem: "button-deploy"))
            #expect(PictureFileName.isTouchbaraName(name, forItem: "button-deploy"))
        }
    }

    /// Input: a 16 by 16 picture picked twice, then a 20 by 20 picture picked. Expected: the two picks of
    /// the first picture give the same name, and the other picture gives a different one. Why: the name
    /// follows the content, so a new picture of a button always gives it a new name, which is what makes
    /// Save write it.
    @Test("the same picture gives the same name, and a different picture a different one")
    func nameFollowsTheContent() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            let first = folder.appending(path: "picked/first.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 16, height: 16), to: first)
            let other = folder.appending(path: "picked/other.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 20, height: 20), to: other)
            let name = try #require(tab.draft.importPicture(fileAt: first, forItem: "button-deploy"))
            let again = try #require(tab.draft.importPicture(fileAt: first, forItem: "button-deploy"))
            let different = try #require(tab.draft.importPicture(fileAt: other, forItem: "button-deploy"))
            #expect(name == again, "the same bytes give the same name")
            #expect(name != different, "other bytes give another name")
        }
    }
}
