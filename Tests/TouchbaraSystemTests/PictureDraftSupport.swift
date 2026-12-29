import CoreGraphics
import Foundation
import ImageIO
import TouchbaraCore
import TouchbaraSystem

/// The fake Trash of the picture tests. `trashItem(at:)` records the call, runs `onTrash` and then moves the file
/// into a fake trash folder inside the test's temporary folder. A test therefore sees the file leave `images/` and
/// find it in the fake trash, which shows the sweep moved the file and did not unlink it. The user's Trash is never
/// touched.
final class FakeFileTrash: FileTrashing {
    private let trashFolder: URL
    /// The files the sweep asked to trash, in call order, as they were given.
    private(set) var trashed: [URL] = []
    /// Called with each file before it is moved, so a test can read what the disk held at that moment.
    var onTrash: ((URL) -> Void)?

    init(trashFolder: URL) {
        self.trashFolder = trashFolder
    }

    func trashItem(at url: URL) throws {
        trashed.append(url)
        onTrash?(url)
        try FileManager.default.createDirectory(at: trashFolder, withIntermediateDirectories: true)
        let target = trashFolder.appending(path: "\(UUID().uuidString)-\(url.lastPathComponent)")
        try FileManager.default.moveItem(at: url, to: target)
    }

    /// The names of the files in the fake trash folder, in no particular order. Empty when nothing was moved there.
    var trashContents: [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: trashFolder.path)) ?? []
    }
}

/// Why a picture test could not set itself up. These are failures of the test, not of the rule under test.
enum PictureTestError: Error {
    /// The bytes written as config.json do not parse as a config document.
    case notADocument
    /// The system could not make the picture bytes a test asks for.
    case notMade
}

/// The picture bytes and the files the picture tests write. Every file is written inside a test's temporary folder.
enum PictureFixture {
    /// A small SVG drawing, which the picture rule refuses.
    static let svgBytes = Data(
        "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\"></svg>".utf8)

    /// Writes `data` to `url`, making the folder above it when it is missing.
    static func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    /// A PNG of a solid red picture of `width` by `height` pixels, encoded by the system.
    static func solidPNG(width: Int, height: Int) throws -> Data {
        try encodePNG(solidImage(width: width, height: height, gray: false))
    }

    /// A PNG of a solid grey picture of `width` by `height` pixels. It is small in bytes, so it is refused for its
    /// pixel count alone.
    static func solidGrayPNG(width: Int, height: Int) throws -> Data {
        try encodePNG(solidImage(width: width, height: height, gray: true))
    }

    /// A PNG of exactly `size` bytes: a small red picture with one text chunk added before its end marker. The chunk is
    /// ignored by the picture reader, so the file is still a picture of the same size as the picture it holds.
    static func pngOfExactSize(_ size: Int) throws -> Data {
        let base = try solidPNG(width: 16, height: 16)
        let needed = size - base.count
        // A chunk is 12 bytes around its data. Its data is the keyword "a", a NUL byte and then the text.
        guard needed >= 14 else { throw PictureTestError.notMade }
        let dataLength = needed - 12
        var chunkData = Data([0x61, 0x00])
        chunkData.append(Data(repeating: 0x78, count: dataLength - 2))
        let type = Data("tEXt".utf8)
        var chunk = bigEndian(UInt32(dataLength))
        chunk.append(type)
        chunk.append(chunkData)
        chunk.append(bigEndian(crc32(of: type + chunkData)))
        let endMarker = base.count - 12
        return Data(base.prefix(endMarker)) + chunk + Data(base.suffix(12))
    }

    /// The width and height of the first picture in `data`, read from its properties, or nil when they cannot be read.
    static func pixelSize(of data: Data) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else {
            return nil
        }
        return (width, height)
    }

    /// True when `data` starts with the eight bytes every PNG file starts with.
    static func isPNG(_ data: Data) -> Bool {
        data.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    }

    /// A solid picture of `width` by `height` pixels, red or grey.
    private static func solidImage(width: Int, height: Int, gray: Bool) throws -> CGImage {
        let space = gray ? CGColorSpaceCreateDeviceGray() : CGColorSpaceCreateDeviceRGB()
        let info = gray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
        let fill = gray ? CGColor(gray: 0.5, alpha: 1) : CGColor(red: 1, green: 0, blue: 0, alpha: 1)
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: info)
        else {
            throw PictureTestError.notMade
        }
        context.setFillColor(fill)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        guard let image = context.makeImage() else { throw PictureTestError.notMade }
        return image
    }

    /// The PNG bytes of `image`, written by the system's own encoder.
    private static func encodePNG(_ image: CGImage) throws -> Data {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil)
        else {
            throw PictureTestError.notMade
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw PictureTestError.notMade }
        return output as Data
    }

    /// The four bytes of `value` in big-endian order, as PNG writes its lengths and checksums.
    private static func bigEndian(_ value: UInt32) -> Data {
        withUnsafeBytes(of: value.bigEndian) { Data($0) }
    }

    /// The CRC-32 of `data`, the checksum every PNG chunk ends with.
    private static func crc32(of data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc = crcTable[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFF_FFFF
    }

    /// The table of the CRC-32 that PNG uses, built once.
    private static let crcTable: [UInt32] = (0..<256).map { index in
        var value = UInt32(index)
        for _ in 0..<8 {
            value = value & 1 == 1 ? 0xEDB8_8320 ^ (value >> 1) : value >> 1
        }
        return value
    }
}

/// A tab over a config file in a test's temporary folder: the draft that reads it, the fake Trash it sweeps into,
/// and the paths the tests look at.
struct PictureTab {
    /// The path the tab opens. It is the config file itself, or a symbolic link to it.
    let configURL: URL
    /// The file a save writes: the target of `configURL` when that is a link, else `configURL` itself.
    let realURL: URL
    /// The `images` folder beside `realURL`, where the pictures of the config live.
    let imagesURL: URL
    let trash: FakeFileTrash
    let draft: FunctionsDraft
}

/// Builds the tabs of the picture tests and reads what a save left in the config file.
enum PictureTabs {
    /// The bar width of the tabs: wide enough that the default groups drop nothing, as in the save tests.
    static let barWidth: CGFloat = 1200

    /// The note the tab shows for a picture it cannot take.
    static let pictureNote = "Choose a PNG, JPEG, HEIC, TIFF or PDF up to 2 MB."

    /// The width the builder gives a button in these tests: seven points a title character, 18 points for the icon.
    static let measure = ButtonWidth(titleWidth: { CGFloat($0.count) * 7 }, iconWidth: 18, gap: 4)

    /// The picture name a saved "button-deploy" names in the tests that replace or delete it: its Touchbara form.
    static let savedName = "button-deploy-aaaaaaaa.png"

    /// A builder button titled "deploy" that sends Command-K, with the picture `picture` as its icon.
    static func deployButton(picture: String) -> ButtonDraft {
        var button = ButtonDraft(type: .sendShortcut)
        button.setShortcut(ButtonShortcut(keyCode: 40, modifiers: [.command]))
        button.setTitle("deploy")
        button.setIcon(.picture(picture))
        return button
    }

    /// The default config with one picture button, "button-deploy", which names the picture `picture`. The button
    /// waits in Hidden, or sits in the first group when `shown` is true.
    static func documentWithPictureButton(named picture: String, shown: Bool = false) -> ConfigDocument {
        var document = ConfigDocument.defaults
        let action = BarAction.keystroke(keyCode: 40, modifiers: [.command])
        let item = BarItem(
            id: "button-deploy", kind: .button(action), title: "deploy", image: .picture(picture))
        if shown {
            let first = document.groups[0]
            document.groups[0] = BarGroup(
                id: first.id, name: first.name, symbol: first.symbol, items: first.items + [item])
        } else {
            document.unused = [item]
        }
        return document
    }

    /// Writes a 16 by 16 PNG as `picture` in the `images` folder beside config.json in `folder`.
    static func putSavedPicture(_ picture: String, in folder: URL) throws {
        let png = try PictureFixture.solidPNG(width: 16, height: 16)
        try PictureFixture.write(png, to: folder.appending(path: "images/\(picture)"))
    }

    /// Writes a 24 by 24 PNG to "picked/new.png" in `folder`, as a file the user picked, and returns its URL.
    static func pickedPicture(in folder: URL) throws -> URL {
        let picked = folder.appending(path: "picked/new.png")
        try PictureFixture.write(try PictureFixture.solidPNG(width: 24, height: 24), to: picked)
        return picked
    }

    /// Writes `document` as config.json in `folder` and opens a tab on it, which loads at the wide bar. With `linked`,
    /// the document is written to real/config.json and config.json is a symbolic link to it. Throws when the tab does
    /// not load.
    static func makeTab(
        in folder: URL, document: ConfigDocument = .defaults, linked: Bool = false
    ) throws -> PictureTab {
        let configURL = folder.appending(path: "config.json")
        let realURL = linked ? folder.appending(path: "real/config.json") : configURL
        let bytes = try document.encoded()
        try PictureFixture.write(bytes, to: realURL)
        if linked {
            try FileManager.default.createSymbolicLink(at: configURL, withDestinationURL: realURL)
        }
        let trash = FakeFileTrash(
            trashFolder: folder.appending(path: "fake-trash", directoryHint: .isDirectory))
        let owner = ConfigOwner(
            startup: ConfigStartup(config: try parsed(bytes), message: nil, note: nil, access: .open),
            configURL: configURL, locate: ConfigLocation.editedFile(for:), access: DiskConfigFiles())
        let draft = FunctionsDraft(
            fileURL: configURL, access: DiskConfigFiles(), owner: owner, trasher: trash)
        guard draft.load(layer: nil, barWidth: barWidth) else {
            throw PictureTestError.notADocument
        }
        return PictureTab(
            configURL: configURL, realURL: realURL,
            imagesURL: realURL.deletingLastPathComponent().appending(
                path: "images", directoryHint: .isDirectory),
            trash: trash, draft: draft)
    }

    /// The item `id` as the config file holds it now, in a group or in Hidden. Nil when the file holds no such item.
    static func savedItem(_ id: String, in tab: PictureTab) throws -> BarItem? {
        let document = try parsed(Data(contentsOf: tab.realURL))
        let shown = document.groups.flatMap { document.items(for: $0.id) ?? [] }
        return (shown + document.unused).first { $0.id == id }
    }

    /// The id a builder button got, whether it was shown or waits in Hidden. Nil for a button that was not added.
    static func addedID(_ outcome: ButtonAddOutcome?) -> String? {
        switch outcome {
        case .shown(let id), .hidden(let id):
            return id
        case .notEditable, .refused, nil:
            return nil
        }
    }

    /// The config document the bytes hold. Throws when they are not a config document.
    private static func parsed(_ bytes: Data) throws -> ConfigDocument {
        guard case .document(let document) = ConfigParser.parse(bytes) else {
            throw PictureTestError.notADocument
        }
        return document
    }
}
