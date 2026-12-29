import CoreGraphics
import Foundation
import TouchbaraCore

/// The notes of the picture picker of the builder.
public enum PictureNote {
    /// The note for a picture the builder may not take: another file type, a file over 2 MB, or a picture over 25
    /// megapixels.
    public static let refused = "Choose a PNG, JPEG, HEIC, TIFF or PDF up to 2 MB."
}

/// The builder's actions of the Settings > Functions tab: add, replace and delete a button through the draft,
/// pick a picture for it, and tell whether a picture the config names can be read.
extension FunctionsDraft {
    /// Adds the button `button`, built in the builder, after the item `selected` (nil for the end of the bar), sized
    /// by `width`. The button takes the id its title makes, free across every group and Hidden. Returns the outcome of
    /// the add, or nil when no draft is loaded or the draft is frozen. A picture the button names is kept in memory
    /// until Save.
    public func addButton(
        _ button: ButtonDraft, after selected: String?, width: ButtonWidth
    ) -> ButtonAddOutcome? {
        guard !isFrozen, let current = session else { return nil }
        let id = current.freeButtonID(base: button.baseID)
        guard let item = pictureNamed(button, forItem: id).item(id: id) else { return .notEditable }
        var edited = current
        let outcome = edited.addButton(item, after: selected, width: width)
        switch outcome {
        case .shown:
            store(edited)
        case .hidden:
            store(edited)
            refuse(note: EditRefusalNote.fullBar)
        case .notEditable:
            break
        case .refused(let reason):
            refuse(note: EditRefusalNote.text(for: reason))
        }
        return outcome
    }

    /// Replaces the button `id` with `button`, sized by `width`. Returns whether the draft took the change.
    public func replaceButton(_ id: String, with button: ButtonDraft, width: ButtonWidth) -> Bool {
        guard !isFrozen else { return false }
        guard let item = pictureNamed(button, forItem: id).item(id: id) else { return false }
        return apply { $0.replaceButton(id, with: item, width: width) }
    }

    /// Deletes the button `id` from the bar and from Hidden. Returns whether the draft took the change.
    public func deleteButton(_ id: String) -> Bool {
        apply { $0.deleteButton(id) }
    }

    /// Reads the picture file at `url` with the picture loader of the bar, keeps it in the draft under
    /// the Touchbara name of the item `itemID`, and returns that name. Returns nil when the picture is
    /// refused, and the message of the tab then carries the refusal note. A frozen draft refuses every
    /// picture, with no note.
    /// Nothing is written into `images` until Save.
    public func importPicture(fileAt url: URL, forItem itemID: String) -> String? {
        guard !isFrozen else { return nil }
        guard let image = PictureLoader().load(fileAt: url), let png = PictureEncoding.pngData(of: image)
        else {
            refuse(note: PictureNote.refused)
            return nil
        }
        let picked = PendingPicture(hash: PictureEncoding.contentHash(of: png), png: png)
        let name = PictureFileName.name(forItem: itemID, hash: picked.hash)
        pendingPictures[name] = picked
        if message == PictureNote.refused {
            message = nil
            onChange?()
        }
        return name
    }

    /// True when the picture `name` that the config names cannot be read from `images/`: its file is absent, or the
    /// name could leave `images/` (it has `/` or `..`), and such a name is never read. A picture the draft
    /// holds in memory is not missing, since Save writes it.
    public func pictureIsMissing(_ name: String) -> Bool {
        guard PictureFileName.isPlain(name) else { return true }
        if pendingPictures[name] != nil { return false }
        guard let folder = picturesFolder else { return true }
        return PictureLoader().load(named: name, in: folder) == nil
    }

    /// The picture the draft holds in memory under `name`, decoded for drawing, or nil when the draft holds no such
    /// picture. The sheet draws a picked picture from here until Save writes it.
    public func pickedPicture(named name: String) -> CGImage? {
        pendingPictures[name].flatMap { PictureLoader().decode($0.png) }
    }

    /// Writes the picked pictures that `config` names, before config.json is written. Returns the failed outcome for
    /// the first picture that cannot be written, or nil when every picture the config names is on disk.
    func savePictures(of config: ConfigDocument, file: URL, to pictures: PictureStore) -> EditSaveOutcome? {
        for name in Self.pictureNames(in: config).map({ $0.fileName }) {
            guard let picked = pendingPictures[name] else { continue }
            do {
                try pictures.write(picked.png, named: name)
            } catch {
                let note = "Could not save the picture \(name), so \(file.lastPathComponent) was not changed."
                return .failed(message: note)
            }
        }
        return nil
    }

    /// Ends the picked pictures of a save. A save that replaced config.json moves the pictures the saved config no
    /// longer names to the Trash, and a save that wrote config.json or a draft file ends the picked pictures, since
    /// they are on disk now. A save that wrote nothing keeps them, so the next Save can write them.
    func finishPictures(
        after outcome: EditSaveOutcome, saving current: EditSession, to pictures: PictureStore
    ) {
        switch outcome {
        case .written:
            if let failure = sweepFailure(of: current, in: pictures) {
                message = failure
            }
            pendingPictures = [:]
        case .draftWritten:
            pendingPictures = [:]
        case .unchanged, .failed:
            break
        }
    }

    /// The picture that `button` shows, renamed for `id` when it is a picked picture named for
    /// another id: the picture takes the name of the item it becomes, and its bytes move with it. Any
    /// other picture keeps its name.
    private func pictureNamed(_ button: ButtonDraft, forItem id: String) -> ButtonDraft {
        guard case .picture(let picked) = button.icon, let pending = pendingPictures[picked] else {
            return button
        }
        let name = PictureFileName.name(forItem: id, hash: pending.hash)
        guard name != picked else { return button }
        pendingPictures[name] = pending
        var named = button
        named.setIcon(.picture(name))
        return named
    }

    /// Moves to the Trash the pictures the loaded config named and the saved one does not name. Returns the message of
    /// the first move that failed, or nil when every move worked.
    private func sweepFailure(of current: EditSession, in pictures: PictureStore) -> String? {
        let saved = Set(Self.pictureNames(in: current.resultingConfig).map({ $0.fileName }))
        do {
            try pictures.sweep(Self.pictureNames(in: current.original), keeping: saved)
            return nil
        } catch PictureStoreError.trashFailed(let name, _) {
            return "Could not move \(name) to the Trash, so it is still in images."
        } catch {
            return "Could not move a picture to the Trash, so it is still in images."
        }
    }

    /// The picture names the items of `config` name, each with the id of its item.
    private static func pictureNames(in config: ConfigDocument) -> [(itemID: String, fileName: String)] {
        config.allItems.compactMap { item -> (itemID: String, fileName: String)? in
            guard case .picture(let name)? = item.image else { return nil }
            return (itemID: item.id, fileName: name)
        }
    }
}
