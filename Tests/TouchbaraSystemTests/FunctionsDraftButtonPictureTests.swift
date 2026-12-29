import Foundation
import Testing
import TouchbaraCore
import TouchbaraSystem

/// Deleting a button with a picture in the Settings > Functions draft. On Save, the picture file of a
/// deleted button goes to the Trash only when the saved config no longer names it, when its name is the Touchbara
/// name of the deleted button, and when it is a regular file in a real `images/` folder. Every file is in a temporary
/// folder, and the Trash is a fake.
@Suite("Functions draft: deleting a button with a picture")
struct FunctionsDraftButtonPictureTests {
    /// Input: the saved "button-deploy", shown in a group, with its picture "button-deploy-aaaaaaaa.png" in
    /// `images/`. The button is deleted and the draft saved. Expected: the delete is accepted, the save writes, the
    /// picture is the only file moved to the Trash, and it has left `images/`. Why: the picture file of a
    /// deleted button is removed on Save.
    @Test("deleting a button with a picture removes its file on Save")
    func deletedButtonsPictureGoesToTheTrash() throws {
        try withTemporaryDirectory { folder in
            try PictureTabs.putSavedPicture(PictureTabs.savedName, in: folder)
            let document = PictureTabs.documentWithPictureButton(named: PictureTabs.savedName, shown: true)
            let tab = try PictureTabs.makeTab(in: folder, document: document)
            #expect(tab.draft.deleteButton("button-deploy"), "the button is deleted")
            #expect(tab.draft.save() == .written)
            #expect(tab.trash.trashed.map(\.lastPathComponent) == [PictureTabs.savedName])
            let path = tab.imagesURL.appending(path: PictureTabs.savedName).path
            #expect(FileManager.default.fileExists(atPath: path) == false, "the picture has left images")
        }
    }

    /// Input: "button-deploy" and "button-other", both naming "button-deploy-aaaaaaaa.png", which is in `images/`.
    /// "button-deploy" is deleted and the draft saved. Expected: the save writes, nothing is trashed, and the file
    /// stays. Why: a picture that another item still names is kept, and the saved config still names it
    /// through "button-other".
    @Test("a picture another button still names is kept")
    func pictureSharedWithAnotherButtonIsKept() throws {
        try withTemporaryDirectory { folder in
            try PictureTabs.putSavedPicture(PictureTabs.savedName, in: folder)
            var document = PictureTabs.documentWithPictureButton(named: PictureTabs.savedName, shown: true)
            let action = BarAction.keystroke(keyCode: 41, modifiers: [.command])
            let other = BarItem(
                id: "button-other", kind: .button(action), title: "other",
                image: .picture(PictureTabs.savedName))
            document.unused = [other]
            let tab = try PictureTabs.makeTab(in: folder, document: document)
            #expect(tab.draft.deleteButton("button-deploy"), "the button is deleted")
            #expect(tab.draft.save() == .written)
            #expect(tab.trash.trashed.isEmpty, "another button still names the picture")
            let path = tab.imagesURL.appending(path: PictureTabs.savedName).path
            #expect(FileManager.default.fileExists(atPath: path), "the file stays in images")
        }
    }

    /// Input: the saved "button-deploy", shown, whose picture is the hand-named file "my-photo.png" in `images/`.
    /// The button is deleted and the draft saved. Expected: the save writes, and "my-photo.png" is neither trashed
    /// nor removed. Why: only the Touchbara name of the deleted button is ever a candidate, so a file
    /// the user named by hand is kept.
    @Test("a hand-named picture of a deleted button is never trashed")
    func handNamedPictureIsNeverTrashed() throws {
        try withTemporaryDirectory { folder in
            try PictureTabs.putSavedPicture("my-photo.png", in: folder)
            let document = PictureTabs.documentWithPictureButton(named: "my-photo.png", shown: true)
            let tab = try PictureTabs.makeTab(in: folder, document: document)
            #expect(tab.draft.deleteButton("button-deploy"), "the button is deleted")
            #expect(tab.draft.save() == .written)
            #expect(tab.trash.trashed.isEmpty, "a hand-named file is never a candidate")
            let path = tab.imagesURL.appending(path: "my-photo.png").path
            #expect(FileManager.default.fileExists(atPath: path), "the hand-named file stays in images")
        }
    }

    /// Input: the saved "button-deploy", shown, whose picture name "button-deploy-aaaaaaaa.png" is a symbolic link
    /// in `images/` to "outside.png" in the config folder. The button is deleted and the draft saved. Expected:
    /// nothing is trashed, the entry is still a link, and "outside.png" is still there. Why: the sweep moves
    /// regular files only, so a link is never moved and the file it points at is never touched.
    @Test("a symbolic link named like a picture is never trashed, and its target is left alone")
    func symbolicLinkNamedLikePictureIsNeverTrashed() throws {
        try withTemporaryDirectory { folder in
            let outside = folder.appending(path: "outside.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 16, height: 16), to: outside)
            let document = PictureTabs.documentWithPictureButton(named: PictureTabs.savedName, shown: true)
            let tab = try PictureTabs.makeTab(in: folder, document: document)
            try FileManager.default.createDirectory(at: tab.imagesURL, withIntermediateDirectories: true)
            let link = tab.imagesURL.appending(path: PictureTabs.savedName)
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
            #expect(tab.draft.deleteButton("button-deploy"), "the button is deleted")
            #expect(tab.draft.save() == .written)
            #expect(tab.trash.trashed.isEmpty, "a link is never a candidate")
            let target = try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)
            #expect(target != nil, "the entry is still a link")
            #expect(FileManager.default.fileExists(atPath: outside.path), "the link's target is still there")
        }
    }

    /// Input: `images/` is a symbolic link to "elsewhere/", which holds the saved picture "button-deploy-aaaaaaaa.png".
    /// The button is deleted and the draft saved. Expected: nothing is trashed, and the picture stays in
    /// "elsewhere/". Why: the sweep works only in a real `images/` folder, so the pictures of another
    /// folder are never removed through a link.
    @Test("deleting a button never sweeps an images folder that is a link")
    func linkedImagesFolderIsNeverSweptOnDelete() throws {
        try withTemporaryDirectory { folder in
            let elsewhere = folder.appending(path: "elsewhere", directoryHint: .isDirectory)
            let picture = elsewhere.appending(path: PictureTabs.savedName)
            try PictureFixture.write(try PictureFixture.solidPNG(width: 16, height: 16), to: picture)
            let document = PictureTabs.documentWithPictureButton(named: PictureTabs.savedName, shown: true)
            let tab = try PictureTabs.makeTab(in: folder, document: document)
            try FileManager.default.createSymbolicLink(at: tab.imagesURL, withDestinationURL: elsewhere)
            #expect(tab.draft.deleteButton("button-deploy"), "the button is deleted")
            #expect(tab.draft.save() == .written)
            #expect(tab.trash.trashed.isEmpty, "a linked images folder is never swept")
            #expect(FileManager.default.fileExists(atPath: picture.path), "the picture stays in elsewhere")
        }
    }
}
