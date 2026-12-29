import Foundation
import Testing
import TouchbaraSystem

/// The missing-picture fallback of the Settings > Functions draft. A picture the config names is missing
/// when its file is not in `images/`. A name that could leave `images/`, one with `/` or `..`, is missing
/// even when a valid file sits where the name points. Every file is in a temporary folder.
@Suite("Functions draft: a picture the config names but cannot be read is missing")
struct FunctionsDraftPictureMissingTests {
    /// Input: a config whose "button-deploy" names "button-deploy-aaaaaaaa.png", with no file of that name in
    /// `images/`. Expected: the draft reports the picture as missing; once the file is written into `images/`, it
    /// does not. Why: a picture deleted from `images/` shows as missing, and only the file being there
    /// clears that.
    @Test("a picture file absent from images is missing, and present once it is written")
    func absentPictureIsMissing() throws {
        try withTemporaryDirectory { folder in
            let name = PictureTabs.savedName
            let tab = try PictureTabs.makeTab(
                in: folder, document: PictureTabs.documentWithPictureButton(named: name))
            #expect(tab.draft.pictureIsMissing(name), "no file of that name is in images")
            try PictureTabs.putSavedPicture(name, in: folder)
            #expect(tab.draft.pictureIsMissing(name) == false, "the file is in images now")
        }
    }

    /// Input: a config whose button names "../x.png", a valid picture at `x.png` beside `images/` (the file that
    /// "../x.png" would reach), and a valid picture at `images/sub/x.png`, which "sub/x.png" would reach. Expected:
    /// both names are missing although their files exist, and the plain name "x.png" of a file in `images/` is
    /// present. Why: a name with `/` or `..` is refused as missing and never read, so a hand-edited
    /// config cannot read a file outside `images/`.
    @Test("a name that leaves images is missing even when a valid file sits where it points")
    func nameLeavingImagesIsMissing() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(
                in: folder, document: PictureTabs.documentWithPictureButton(named: "../x.png"))
            let picture = try PictureFixture.solidPNG(width: 16, height: 16)
            try PictureFixture.write(picture, to: folder.appending(path: "x.png"))
            try PictureFixture.write(picture, to: tab.imagesURL.appending(path: "sub/x.png"))
            #expect(tab.draft.pictureIsMissing("../x.png"), "the name leaves images, so it is never read")
            #expect(tab.draft.pictureIsMissing("sub/x.png"), "a name with a slash is never read")
            try PictureFixture.write(picture, to: tab.imagesURL.appending(path: "x.png"))
            #expect(
                tab.draft.pictureIsMissing("x.png") == false, "a plain name of a file in images is present")
        }
    }
}
