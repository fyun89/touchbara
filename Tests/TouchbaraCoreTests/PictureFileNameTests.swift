import Testing

@testable import TouchbaraCore

/// The rule a picture's file name in `images/` has to pass: a plain name, with no slash, no `..` and no
/// leading dot. The reader keeps any name it is given, and this rule decides which names are read from
/// the folder at all.
@Suite("Picture file names in images/")
struct PictureFileNameTests {
    /// Input: "button-deploy-1a2b3c4d.png", the form the app writes, and "icon.png", a name a person gives by hand.
    /// Expected: both are plain. Why: the pictures the app saves and the hand-named files in images/ are read.
    @Test("a plain file name is accepted")
    func plainNameIsAccepted() {
        #expect(PictureFileName.isPlain("button-deploy-1a2b3c4d.png"))
        #expect(PictureFileName.isPlain("icon.png"))
    }

    /// Input: "icon.png" as a control, then "../x.png", "a/b.png", ".hidden.png", "a..b.png" and "". Expected: the
    /// control is plain, and each other name is refused. Why: a slash or two dots can point outside images/, a leading
    /// dot is a hidden file, and an empty name names nothing, so none of them is ever read.
    @Test("a name with a slash, two dots or a leading dot, and an empty name, is refused")
    func unsafeNamesAreRefused() {
        #expect(PictureFileName.isPlain("icon.png"), "the control name must be plain")
        for name in ["../x.png", "a/b.png", ".hidden.png", "a..b.png", ""] {
            #expect(PictureFileName.isPlain(name) == false, "'\(name)' must be refused")
        }
    }
}
