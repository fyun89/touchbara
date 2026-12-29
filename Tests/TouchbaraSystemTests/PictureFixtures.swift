import CoreGraphics
import Foundation
import ImageIO

/// Writes the picture files the loader tests read. The files come from the system's own writers, so a test knows the
/// size and the type of what the loader is given. Every file is written inside a test's temporary folder.
enum PictureFixtures {
    /// Why a fixture could not be written: the system does not write that type, or the write did not finish.
    enum WriteError: Error {
        case unsupported(String)
        case unfinished(String)
    }

    /// Writes a solid red picture of `width` by `height` pixels to `url`, in the image type `type` (a type identifier
    /// such as "public.png"). Returns the bytes written, so a test knows the exact size of the file.
    @discardableResult
    static func writePicture(to url: URL, type: String, width: Int, height: Int) throws -> Data {
        guard let image = redImage(width: width, height: height) else {
            throw WriteError.unfinished("the red image")
        }
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, type as CFString, 1, nil) else {
            throw WriteError.unsupported(type)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw WriteError.unfinished(type)
        }
        return try Data(contentsOf: url)
    }

    /// Writes a one-page PDF of `width` by `height` points to `url`, with a red square over the whole page.
    static func writePDF(to url: URL, width: CGFloat, height: CGFloat) throws {
        var box = CGRect(x: 0, y: 0, width: width, height: height)
        guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else {
            throw WriteError.unfinished("the PDF context")
        }
        context.beginPDFPage(nil)
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(box)
        context.endPDFPage()
        context.closePDF()
    }

    /// Creates the `images` folder inside `folder` and returns its URL, which is where the loader reads pictures from.
    static func makeImagesFolder(in folder: URL) throws -> URL {
        let images = folder.appending(path: "images", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
        return images
    }

    /// A red bitmap of `width` by `height` pixels, or nil when the system cannot make one.
    private static func redImage(width: Int, height: Int) -> CGImage? {
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else {
            return nil
        }
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }
}
