import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import TouchbaraCore

/// The `images/` folder beside config.json, as a save uses it: it writes a picture under its name, and it sweeps the
/// pictures that no saved item names to the Trash. Nothing is ever unlinked: a picture leaves
/// the folder only through the trasher. A link is never written over, moved or followed.
public struct PictureStore {
    /// The `images/` folder the store works in.
    public let imagesFolder: URL
    /// Moves the swept pictures to the Trash.
    public let trasher: any FileTrashing

    public init(imagesFolder: URL, trasher: any FileTrashing) {
        self.imagesFolder = imagesFolder
        self.trasher = trasher
    }

    /// Writes `png` as the file `name` in `imagesFolder`, making the folder when it is missing. Throws when `name` is
    /// not a plain name (see `isSafeName`), when `imagesFolder` is a link or not a folder (a picture is never written
    /// through one), when a different file or a link already holds `name`, or when the file cannot be written. A file
    /// that already holds the same bytes is left as it is, so saving the same picture twice writes it once.
    public func write(_ png: Data, named name: String) throws {
        guard Self.isSafeName(name) else {
            throw PictureStoreError.invalidName(name)
        }
        let folder = Self.plainPath(imagesFolder)
        try Self.ensureFolder(atPath: folder)
        let destination = folder + "/" + name
        switch Self.entry(atPath: destination) {
        case .missing:
            try Self.writeNew(png, toPath: destination, name: name)
        case .regularFile where Self.holds(png, atPath: destination):
            return
        default:
            throw PictureStoreError.nameTaken(name)
        }
    }

    /// Moves to the Trash each candidate picture that no saved name keeps. A candidate is moved only when its file name
    /// is a plain name that is the Touchbara name of its item, no saved name is the same, and it is a regular file in a
    /// real `imagesFolder`. A link is never moved, and the file a link points to is never touched. Every candidate is
    /// tried, and the first move that fails is thrown once the others have been tried.
    public func sweep(
        _ candidates: [(itemID: String, fileName: String)], keeping savedNames: Set<String>
    ) throws {
        let folder = Self.plainPath(imagesFolder)
        guard Self.entry(atPath: folder) == .directory else { return }
        var firstFailure: PictureStoreError?
        for candidate in candidates where Self.isSweepable(candidate, in: folder, keeping: savedNames) {
            do {
                try trasher.trashItem(at: URL(fileURLWithPath: folder).appending(path: candidate.fileName))
            } catch {
                let failure = PictureStoreError.trashFailed(
                    name: candidate.fileName, reason: error.localizedDescription)
                firstFailure = firstFailure ?? failure
            }
        }
        if let firstFailure {
            throw firstFailure
        }
    }

    /// True when `candidate` may be moved: its name is a safe name that is the Touchbara name of its item, no saved
    /// item names it, and the file is a regular file in `folder`, not a link.
    private static func isSweepable(
        _ candidate: (itemID: String, fileName: String), in folder: String, keeping savedNames: Set<String>
    ) -> Bool {
        isSafeName(candidate.fileName)
            && PictureFileName.isTouchbaraName(candidate.fileName, forItem: candidate.itemID)
            && !savedNames.contains(candidate.fileName)
            && entry(atPath: folder + "/" + candidate.fileName) == .regularFile
    }

    /// True when `name` is a plain file name with no NUL byte. A `/` or `..` could lead out of the folder, and a NUL
    /// byte cuts the path the system reads short, so either could reach a file other than the one the name shows.
    private static func isSafeName(_ name: String) -> Bool {
        PictureFileName.isPlain(name) && !name.utf8.contains(0)
    }

    /// Makes `folder` when it is missing. A link, or a file that is not a folder, is refused, since no picture is ever
    /// written through a link.
    private static func ensureFolder(atPath folder: String) throws {
        switch entry(atPath: folder) {
        case .directory:
            return
        case .missing:
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: false)
        case .regularFile, .link, .other:
            throw PictureStoreError.notAFolder
        }
    }

    /// Writes `png` to `path`, which holds nothing yet. The bytes go through a temporary file that is renamed into
    /// place, so a failed write leaves no half-written picture behind.
    private static func writeNew(_ png: Data, toPath path: String, name: String) throws {
        do {
            try png.write(to: URL(fileURLWithPath: path), options: .atomic)
        } catch {
            throw PictureStoreError.writeFailed(name: name, reason: error.localizedDescription)
        }
    }

    /// True when the file at `path` holds exactly `png`. A file that cannot be read holds nothing that matches.
    private static func holds(_ png: Data, atPath path: String) -> Bool {
        (try? Data(contentsOf: URL(fileURLWithPath: path))) == png
    }

    /// What a path is on disk, read without following a link at its end.
    private enum Entry: Equatable {
        case missing
        case regularFile
        case directory
        case link
        case other
    }

    /// What is at `path`, as `lstat` reads it: a link is reported as a link and never as the file it points to.
    private static func entry(atPath path: String) -> Entry {
        var info = stat()
        guard lstat(path, &info) == 0 else { return .missing }
        switch info.st_mode & S_IFMT {
        case S_IFREG:
            return .regularFile
        case S_IFDIR:
            return .directory
        case S_IFLNK:
            return .link
        default:
            return .other
        }
    }

    /// The path of `url` with no trailing slash. A slash at the end makes the system follow a link when it reads the
    /// folder, so every folder is checked by the path cut here, as the picture loader cuts it.
    private static func plainPath(_ url: URL) -> String {
        var path = url.path(percentEncoded: false)
        while path.count > 1 && path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }
}

/// Why a picture was not written, or not moved to the Trash. A save names the picture it was working on.
public enum PictureStoreError: Error, Equatable {
    /// The name is not a plain file name or holds a NUL byte, so it could leave `images` or reach another file.
    case invalidName(String)
    /// `images` is a link, or a file that is not a folder, so no picture is written beside the config file.
    case notAFolder
    /// A different file, or a link, already holds the name, so the picture is not written over it.
    case nameTaken(String)
    /// The picture could not be written.
    case writeFailed(name: String, reason: String)
    /// The picture could not be moved to the Trash.
    case trashFailed(name: String, reason: String)
}

/// A picture the draft holds in memory until a save writes it: the eight lowercase hex digits of its content
/// hash, which its name carries, and the PNG bytes it is written as.
struct PendingPicture: Equatable {
    /// The eight lowercase hex digits of the content hash.
    let hash: String
    /// The PNG bytes of the picture, at most 64 by 64 pixels.
    let png: Data
}

/// How a picked picture is written and named: as PNG bytes from the system's encoder, and with the first four bytes of
/// their SHA-256 as the eight hex digits of its name.
public enum PictureEncoding {
    /// The PNG bytes of `image`, or nil when the system cannot encode it.
    public static func pngData(of image: CGImage) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil)
        else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    /// The first four bytes of the SHA-256 of `data`, in lowercase hex: the eight digits a picture's name carries.
    public static func contentHash(of data: Data) -> String {
        SHA256.hash(data: data).prefix(4).map { String(format: "%02x", $0) }.joined()
    }
}
