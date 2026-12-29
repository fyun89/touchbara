import Foundation
import Testing
import TouchbaraCore
import TouchbaraSystem

/// The picture part of a save in the Settings > Functions draft. Save writes the pictures the draft holds
/// beside the config file, and sweeps the pictures the saved config no longer names to the Trash after the
/// config is written. Revert deletes nothing. Every file is in a temporary folder, and the Trash is a fake.
@Suite("Functions draft: pictures on save and revert")
struct FunctionsDraftPictureSaveTests {
    /// Input: a new button "deploy" with a picked 300 by 200 picture, added, then saved. Expected: the picture is
    /// written into `images` beside config.json as a PNG no larger than 64 by 64 pixels, with its longer side at
    /// 64, and config.json names it on the new button. Why: a picture is kept small and beside the config, so the
    /// config folder stays whole when it is moved.
    @Test("Save writes the picture as a PNG of at most 64 pixels beside config.json, and names it")
    func saveWritesThePictureBesideTheConfig() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            let picked = folder.appending(path: "picked/photo.png")
            try PictureFixture.write(try PictureFixture.solidPNG(width: 300, height: 200), to: picked)
            let name = try #require(tab.draft.importPicture(fileAt: picked, forItem: "button-deploy"))
            let outcome = tab.draft.addButton(
                PictureTabs.deployButton(picture: name), after: nil, width: PictureTabs.measure)
            let id = try #require(PictureTabs.addedID(outcome))
            #expect(id == "button-deploy", "the title gives the id")
            #expect(tab.draft.save() == .written)
            let stored = try Data(contentsOf: tab.imagesURL.appending(path: name))
            #expect(PictureFixture.isPNG(stored), "the file is a PNG")
            let size = try #require(PictureFixture.pixelSize(of: stored))
            #expect(max(size.width, size.height) == 64, "the longer side is 64 pixels")
            #expect(size.width <= 64 && size.height <= 64, "the picture fits 64 by 64")
            let saved = try PictureTabs.savedItem(id, in: tab)
            #expect(saved?.image == .picture(name), "config.json names the picture it wrote")
        }
    }

    /// Input: a picked picture for "button-deploy", where that id is already held by another button, so the new
    /// button is given "button-deploy-2" or a similar free id. Expected: after Save the picture file and the config
    /// name carry the id the button got, not the id the picture was picked for. Why: a picture's name starts with its
    /// item's id, so the sweep can tell whose file it is, and an id that changed must change the name with it.
    @Test("a picture is saved under the id its button gets when the id it was picked for is taken")
    func pictureFollowsTheIdTheButtonGets() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(
                in: folder,
                document: PictureTabs.documentWithPictureButton(named: "button-other-5e6f7a8b.png"))
            let picked = try PictureTabs.pickedPicture(in: folder)
            let name = try #require(tab.draft.importPicture(fileAt: picked, forItem: "button-deploy"))
            let outcome = tab.draft.addButton(
                PictureTabs.deployButton(picture: name), after: nil, width: PictureTabs.measure)
            let id = try #require(PictureTabs.addedID(outcome))
            #expect(id != "button-deploy", "the held button keeps its id")
            #expect(tab.draft.save() == .written)
            let saved = try #require(try PictureTabs.savedItem(id, in: tab))
            guard case .picture(let savedName) = saved.image else {
                Issue.record("the new button must name a picture, got \(String(describing: saved.image))")
                return
            }
            #expect(
                PictureFileName.isTouchbaraName(savedName, forItem: id), "the name starts with the new id")
            #expect(FileManager.default.fileExists(atPath: tab.imagesURL.appending(path: savedName).path))
        }
    }

    /// Input: the saved "button-deploy" with its old picture on disk, the picture replaced by a new one, and then
    /// Save, with a fake Trash that reads config.json when it is asked for the old file. Expected: the new picture is
    /// written, the old file goes to the Trash, and at that moment config.json already named the new picture and not
    /// the old one. Why: a picture is removed only after the config that drops it is on disk, so a failed save never
    /// leaves a button naming a picture that is gone.
    @Test(
        "replacing a picture writes the new file, then trashes the old one once config.json names the new one"
    )
    func replacingPictureTrashesTheOldFileAfterTheWrite() throws {
        try withTemporaryDirectory { folder in
            try PictureTabs.putSavedPicture(PictureTabs.savedName, in: folder)
            let tab = try PictureTabs.makeTab(
                in: folder, document: PictureTabs.documentWithPictureButton(named: PictureTabs.savedName))
            let name = try #require(
                tab.draft.importPicture(
                    fileAt: try PictureTabs.pickedPicture(in: folder), forItem: "button-deploy"))
            #expect(name != PictureTabs.savedName, "a new picture gets a new file name")
            #expect(
                tab.draft.replaceButton(
                    "button-deploy", with: PictureTabs.deployButton(picture: name),
                    width: PictureTabs.measure))
            var configAtTrash: Data?
            tab.trash.onTrash = { _ in configAtTrash = try? Data(contentsOf: tab.realURL) }
            #expect(tab.draft.save() == .written)
            #expect(
                tab.trash.trashed.map(\.lastPathComponent) == [PictureTabs.savedName],
                "the old picture is trashed")
            #expect(FileManager.default.fileExists(atPath: tab.imagesURL.appending(path: name).path))
            let saved = try PictureTabs.savedItem("button-deploy", in: tab)
            #expect(saved?.image == .picture(name), "config.json names the new picture")
            let bytes = try #require(configAtTrash)
            let onDisk = try #require(String(data: bytes, encoding: .utf8))
            #expect(onDisk.contains(name), "config.json named the new picture when the old one went")
            #expect(onDisk.contains(PictureTabs.savedName) == false, "and it no longer named the old one")
        }
    }

    /// Input: the saved picture replaced in the draft, then Revert, then Save. Expected: the draft shows the old
    /// picture again, is clean, Save writes nothing, the new picture is never written, and nothing is trashed, so
    /// the old file is still there. Why: Revert puts the draft back on what the file holds, and it deletes
    /// nothing.
    @Test("Revert keeps the saved picture: nothing is written, trashed or deleted")
    func revertKeepsTheSavedPicture() throws {
        try withTemporaryDirectory { folder in
            try PictureTabs.putSavedPicture(PictureTabs.savedName, in: folder)
            let tab = try PictureTabs.makeTab(
                in: folder, document: PictureTabs.documentWithPictureButton(named: PictureTabs.savedName))
            let name = try #require(
                tab.draft.importPicture(
                    fileAt: try PictureTabs.pickedPicture(in: folder), forItem: "button-deploy"))
            #expect(
                tab.draft.replaceButton(
                    "button-deploy", with: PictureTabs.deployButton(picture: name),
                    width: PictureTabs.measure))
            tab.draft.revert()
            let shown = tab.draft.session?.resultingConfig.unused.first { $0.id == "button-deploy" }
            #expect(shown?.image == .picture(PictureTabs.savedName), "the draft holds the old picture again")
            #expect(tab.draft.isDirty == false)
            #expect(tab.draft.save() == .unchanged, "a clean draft writes nothing")
            #expect(tab.trash.trashed.isEmpty, "nothing is trashed")
            let imagesExist = FileManager.default.fileExists(atPath: tab.imagesURL.appending(path: name).path)
            #expect(imagesExist == false, "the new picture was never written")
            #expect(
                FileManager.default.fileExists(
                    atPath: tab.imagesURL.appending(path: PictureTabs.savedName).path))
        }
    }

    /// Input: a picked picture on a new button, and an `images` entry that is a regular file, so no picture folder
    /// can be made beside config.json. Save runs, then that file is removed and Save runs again. Expected: the first
    /// save fails, config.json keeps its bytes, the draft stays dirty, and the tab holds a message; the second save
    /// writes the picture the draft still holds under its name, and config.json names it. Why: a picture that cannot
    /// be written must not leave a config that names it, and the picture the user picked waits in the draft until the
    /// cause is gone, so one more Save finishes the job.
    @Test("a picture that cannot be written leaves config.json alone, and the next save writes it")
    func unwritablePictureLeavesTheDraftDirty() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            try PictureFixture.write(Data("not a folder".utf8), to: folder.appending(path: "images"))
            let name = try #require(
                tab.draft.importPicture(
                    fileAt: try PictureTabs.pickedPicture(in: folder), forItem: "button-deploy"))
            _ = tab.draft.addButton(
                PictureTabs.deployButton(picture: name), after: nil, width: PictureTabs.measure)
            let before = try Data(contentsOf: tab.realURL)
            let outcome = try #require(tab.draft.save())
            guard case .failed = outcome else {
                Issue.record("a picture that cannot be written must fail the save, not \(outcome)")
                return
            }
            #expect(try Data(contentsOf: tab.realURL) == before, "config.json keeps its bytes")
            #expect(tab.draft.isDirty, "the draft stays dirty, so the changes are not lost")
            #expect(tab.draft.message != nil, "the tab says why the save did not reach the file")
            try FileManager.default.removeItem(at: tab.imagesURL)
            #expect(tab.draft.save() == .written, "the next save writes the picture the draft still holds")
            let picture = tab.imagesURL.appending(path: name)
            #expect(
                FileManager.default.fileExists(atPath: picture.path), "the picture is on disk under its name")
            let saved = try PictureTabs.savedItem("button-deploy", in: tab)
            #expect(saved?.image == .picture(name), "config.json names the picture it now has")
        }
    }

    /// Input: the saved picture replaced in the draft, then another hand writes config.json while the tab is open,
    /// and Save runs. Expected: the save goes beside config.json as config.draft.json, the new picture is written
    /// beside it, the old picture is kept, and nothing is trashed. Why: a save that does not replace config.json
    /// deletes nothing, but the pictures of the draft still have to exist for the draft file to name them.
    @Test("a save that goes beside config.json writes the pictures and trashes nothing")
    func draftFileSaveWritesPicturesAndTrashesNothing() throws {
        try withTemporaryDirectory { folder in
            try PictureTabs.putSavedPicture(PictureTabs.savedName, in: folder)
            let tab = try PictureTabs.makeTab(
                in: folder, document: PictureTabs.documentWithPictureButton(named: PictureTabs.savedName))
            let name = try #require(
                tab.draft.importPicture(
                    fileAt: try PictureTabs.pickedPicture(in: folder), forItem: "button-deploy"))
            #expect(
                tab.draft.replaceButton(
                    "button-deploy", with: PictureTabs.deployButton(picture: name),
                    width: PictureTabs.measure))
            var other = ConfigDocument.defaults
            other.returnClicks = .two
            try other.encoded().write(to: tab.realURL)
            let outcome = try #require(tab.draft.save())
            guard case .draftWritten(.fileChanged, let draftURL) = outcome else {
                Issue.record("the save must go beside config.json, got \(outcome)")
                return
            }
            #expect(draftURL.lastPathComponent == "config.draft.json")
            #expect(FileManager.default.fileExists(atPath: tab.imagesURL.appending(path: name).path))
            #expect(
                FileManager.default.fileExists(
                    atPath: tab.imagesURL.appending(path: PictureTabs.savedName).path))
            #expect(tab.trash.trashed.isEmpty, "nothing is trashed by a save that wrote a draft file")
        }
    }

    /// Input: config.json is a symbolic link to real/config.json, and a picked picture is added and saved. Expected:
    /// the picture is written into real/images, and there is no images folder beside the link. Why: the picture
    /// folder sits beside the file the save really writes, which is the rule for the config folder.
    @Test("a symbolic link to the config keeps its pictures beside the file it links to")
    func linkedConfigKeepsPicturesBesideTheRealFile() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder, linked: true)
            let name = try #require(
                tab.draft.importPicture(
                    fileAt: try PictureTabs.pickedPicture(in: folder), forItem: "button-deploy"))
            _ = tab.draft.addButton(
                PictureTabs.deployButton(picture: name), after: nil, width: PictureTabs.measure)
            #expect(tab.draft.save() == .written)
            let beside = folder.appending(path: "real/images/\(name)").path
            #expect(
                FileManager.default.fileExists(atPath: beside), "the picture is beside the real config file")
            let linkedFolder = folder.appending(path: "images").path
            #expect(
                FileManager.default.fileExists(atPath: linkedFolder) == false,
                "no images folder beside the link")
        }
    }

    /// Input: the bar set to 900 points, which drops items of the default group, and a picked picture added as a new
    /// button. Expected: the button waits in Hidden, the message line shows the bar-full note, and Save writes both
    /// the config and the picture. Why: a button that does not fit goes to Hidden with its picture, and the picture
    /// is still saved.
    @Test("a button added with the bar full waits in Hidden, and its picture is still saved")
    func buttonWaitingInHiddenKeepsItsPicture() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(900)
            let name = try #require(
                tab.draft.importPicture(
                    fileAt: try PictureTabs.pickedPicture(in: folder), forItem: "button-deploy"))
            let outcome = tab.draft.addButton(
                PictureTabs.deployButton(picture: name), after: nil, width: PictureTabs.measure)
            #expect(outcome == .hidden(id: "button-deploy"), "the button waits in Hidden")
            #expect(tab.draft.message != nil, "the message line shows the bar-full note")
            #expect(tab.draft.save() == .written)
            #expect(FileManager.default.fileExists(atPath: tab.imagesURL.appending(path: name).path))
        }
    }
}
