import CoreGraphics
import Foundation
import ImageIO
import TouchbaraCore

/// Reads a button picture from `images/` at the size the bar draws it. A picture named in a folder
/// (`load(named:in:)`) is read only from a plain name in a real folder. A picture at a file URL
/// (`load(fileAt:)`) has its own link rule, stated on that method. Every picture is read only from a regular file that
/// is not a link, is within the byte limit and, for a raster picture, within the pixel limit. Its type is read from its
/// own bytes: PNG, JPEG, HEIC, TIFF or the first page of a PDF. Anything else is refused, and the caller draws what it
/// draws for a missing picture.
///
/// The bar and the picture picker read through the same loader, so a picture the picker accepts is
/// one the bar can draw. The loader never writes, deletes or moves a file.
public struct PictureLoader: Sendable {
    /// The largest picture file, in bytes, that is read: 2 MB, which is 2,097,152 bytes. A file of exactly
    /// this size is read, and a file one byte larger is refused.
    public static let byteLimit = 2_097_152
    /// The most pixels a picture may have, counted from its file before any of it is decoded. A PDF page is
    /// counted in points, one point for one pixel.
    public static let pixelLimit = 25_000_000
    /// The longer side, in pixels, of the picture the loader returns. The bar draws it at 18 points, so this
    /// keeps it sharp on a Retina screen.
    public static let thumbnailSide = 64

    /// The raster types a picture may be, by their type identifiers.
    private static let rasterTypes: Set<String> = ["public.png", "public.jpeg", "public.heic", "public.tiff"]
    /// The first bytes of every PDF file.
    private static let pdfSignature = Data("%PDF-".utf8)

    private let maximumBytes: Int
    private let maximumPixels: Int

    /// The limits a read uses. They are the constants above, unless a caller or a test sets smaller ones.
    public init(maximumBytes: Int = PictureLoader.byteLimit, maximumPixels: Int = PictureLoader.pixelLimit) {
        self.maximumBytes = maximumBytes
        self.maximumPixels = maximumPixels
    }

    /// The picture named `name` in `folder`, as a thumbnail whose longer side is at most `thumbnailSide` pixels, or nil
    /// when it cannot be read. `name` must be a plain file name with no NUL byte, and `folder` must be a real
    /// directory, not a link.
    public func load(named name: String, in folder: URL) -> CGImage? {
        guard PictureFileName.isPlain(name), !name.utf8.contains(0) else { return nil }
        // The folder is opened as a directory and never as a link. The picture is then opened by its name inside that
        // directory, so no path is resolved again after the folder has been checked.
        let directory = open(Self.linkSafePath(folder), O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
        guard directory >= 0 else { return nil }
        defer { close(directory) }
        return readOpened(openat(directory, name, O_RDONLY | O_NONBLOCK | O_NOFOLLOW))
    }

    /// The picture in the file at `url`, read under the same byte, type and pixel limits as a named picture. Only the
    /// last path component is refused when it is a link: a link in a folder above the file is followed. The picture
    /// picker is its caller.
    public func load(fileAt url: URL) -> CGImage? {
        guard url.isFileURL else { return nil }
        let path = Self.linkSafePath(url)
        guard !path.utf8.contains(0) else { return nil }
        return readOpened(open(path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW))
    }

    /// The thumbnail of picture bytes, or nil when they are not a picture of an allowed type, or are over a limit.
    func decode(_ data: Data) -> CGImage? {
        guard data.count <= maximumBytes else { return nil }
        if data.starts(with: Self.pdfSignature) {
            return decodePDF(data)
        }
        return decodeRaster(data)
    }

    /// Reads and decodes the file behind `descriptor`, which is closed here. The file is read only if it is a regular
    /// file within the byte limit, so a pipe, a device or a folder is refused without a read. At most one byte past the
    /// limit is read, so a file that grew after the size check is still refused.
    private func readOpened(_ descriptor: Int32) -> CGImage? {
        guard descriptor >= 0 else { return nil }
        defer { close(descriptor) }
        var attributes = stat()
        guard fstat(descriptor, &attributes) == 0, (attributes.st_mode & S_IFMT) == S_IFREG,
            attributes.st_size <= off_t(maximumBytes)
        else {
            return nil
        }
        guard let data = Self.readBytes(from: descriptor, upTo: maximumBytes + 1), data.count <= maximumBytes
        else {
            return nil
        }
        return decode(data)
    }

    /// A raster picture: its type must be an allowed raster type, and its pixel count, read from the file before any
    /// pixel is decoded, must be within the pixel limit. ImageIO makes the thumbnail and turns the picture upright.
    private func decodeRaster(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let type = CGImageSourceGetType(source) as String?, Self.rasterTypes.contains(type),
            pixelCountFits(source)
        else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: Self.thumbnailSide,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// Whether the first image of `source` has a width and a height, and a pixel count within the limit, all read from
    /// its properties. A picture whose size cannot be read is refused.
    private func pixelCountFits(_ source: CGImageSource) -> Bool {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else {
            return false
        }
        guard width > 0, height > 0 else { return false }
        return Double(width) * Double(height) <= Double(maximumPixels)
    }

    /// The first page of a PDF, drawn into a thumbnail whose longer side is `thumbnailSide` pixels. A page
    /// with more points than the pixel limit is refused, as a raster picture of that many pixels would be.
    private func decodePDF(_ data: Data) -> CGImage? {
        guard let provider = CGDataProvider(data: data as CFData),
            let document = CGPDFDocument(provider),
            let page = document.page(at: 1)
        else {
            return nil
        }
        let box = page.getBoxRect(.mediaBox)
        guard box.width > 0, box.height > 0, Double(box.width) * Double(box.height) <= Double(maximumPixels)
        else {
            return nil
        }
        let scale = CGFloat(Self.thumbnailSide) / max(box.width, box.height)
        let width = max(1, Int((box.width * scale).rounded()))
        let height = max(1, Int((box.height * scale).rounded()))
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else {
            return nil
        }
        let target = CGRect(x: 0, y: 0, width: width, height: height)
        context.concatenate(
            page.getDrawingTransform(.mediaBox, rect: target, rotate: 0, preserveAspectRatio: true))
        context.drawPDFPage(page)
        return context.makeImage()
    }

    /// The path of `url` with no trailing slash. A slash at the end makes the system follow a link: `open` and `lstat`
    /// read "images/" as the folder the link points to. A directory-hinted URL carries that slash, so every path is
    /// cut here.
    private static func linkSafePath(_ url: URL) -> String {
        var path = url.path(percentEncoded: false)
        while path.count > 1 && path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }

    /// The bytes the descriptor holds, up to `limit` of them. Nil when a read fails. A read that is interrupted by a
    /// signal is retried.
    private static func readBytes(from descriptor: Int32, upTo limit: Int) -> Data? {
        var data = Data()
        var chunk = [UInt8](repeating: 0, count: 65_536)
        while data.count < limit {
            let wanted = min(chunk.count, limit - data.count)
            let count = chunk.withUnsafeMutableBytes { read(descriptor, $0.baseAddress, wanted) }
            if count < 0 {
                if errno == EINTR { continue }
                return nil
            }
            if count == 0 { break }
            data.append(chunk, count: count)
        }
        return data
    }
}
