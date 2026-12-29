import AppKit
import CoreGraphics
import TouchbaraSystem

/// The picture files the buttons draw, read from `images/` beside the config file. One owner keeps one
/// cache, keyed by file name, so a picture is read once and drawn from memory after that. Only a picture
/// that loads is kept, so a picture that is missing is read again the next time it is asked for.
/// Main thread only.
final class ItemPictures {
    /// The folder the picture files are read from. It is asked for on each read, so a test can point it elsewhere.
    private let imagesFolder: () -> URL
    private let loader: PictureLoader
    /// The pictures held in memory and not yet saved, by file name. They win over the folder and are never cached: Save
    /// writes them, and the folder then holds them.
    private let pendingImage: (String) -> CGImage?
    /// The pictures that have loaded, keyed by file name.
    private var cache: [String: CGImage] = [:]

    init(
        imagesFolder: @escaping () -> URL = ItemPictures.defaultImagesFolder,
        loader: PictureLoader = PictureLoader(),
        pendingImage: @escaping (String) -> CGImage? = { _ in nil }
    ) {
        self.imagesFolder = imagesFolder
        self.loader = loader
        self.pendingImage = pendingImage
    }

    /// The picture file `name` drawn `side` points on its longer side, with its shape kept. A picture held in memory is
    /// drawn first. It is drawn as it is and is never a template, so the colour of a button never tints it.
    /// Nil when the picture is neither held nor readable.
    func picture(named name: String, side: CGFloat) -> NSImage? {
        guard let source = pendingImage(name) ?? loadedImage(named: name) else { return nil }
        let picture = NSImage(
            cgImage: source, size: Self.fittedSize(width: source.width, height: source.height, side: side))
        picture.isTemplate = false
        return picture
    }

    /// The picture named `name`, from the cache when it has loaded before, else read from the folder and kept.
    private func loadedImage(named name: String) -> CGImage? {
        if let cached = cache[name] {
            return cached
        }
        guard let loaded = loader.load(named: name, in: imagesFolder()) else { return nil }
        cache[name] = loaded
        return loaded
    }

    /// The size of a picture of `width` by `height` pixels drawn `side` points on its longer side.
    private static func fittedSize(width: Int, height: Int, side: CGFloat) -> NSSize {
        let longer = CGFloat(max(width, height))
        guard longer > 0 else { return NSSize(width: side, height: side) }
        let scale = side / longer
        return NSSize(width: CGFloat(width) * scale, height: CGFloat(height) * scale)
    }

    /// The `images` folder beside the config file that is being edited: the same folder as the config file itself.
    static func defaultImagesFolder() -> URL {
        ConfigLocation.editedFile(for: AppSupportPaths.configFile)
            .deletingLastPathComponent()
            .appending(path: "images", directoryHint: .isDirectory)
    }
}
