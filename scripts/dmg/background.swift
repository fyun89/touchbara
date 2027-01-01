// Draws the picture of the disk image's install window: a flat cream field, a coral arrow from the app to the
// Applications folder, and one line of text. The picture is 540 x 360 points. It is drawn at 1x and 2x, and tiffutil
// joins the two into one multi-resolution TIFF.
// Usage: swift scripts/dmg/background.swift OUTPUT_FOLDER
// The folder receives background.tiff, which every release copies into its disk image. Run this again after a design
// change, then commit the file.

import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

// The picture size in points. The 2x picture is the same drawing at twice the pixel density.
let pictureWidth: CGFloat = 540
let pictureHeight: CGFloat = 360

// Colors as 24-bit RGB values.
let creamRGB: UInt32 = 0xFFF4E6
let coralRGB: UInt32 = 0xD9734A
let inkRGB: UInt32 = 0x1D1D1F

// The arrow: a shaft from x 222 to x 318 at y 165, 8 points thick with round ends, and an open head 28 points wide.
// The head's arms are 16 points above and below the shaft at their far ends.
let arrowStartX: CGFloat = 222
let arrowTipX: CGFloat = 318
let arrowY: CGFloat = 165
let arrowThickness: CGFloat = 8
let arrowHeadWidth: CGFloat = 28
let arrowHeadHalfHeight: CGFloat = 16

// The line of text under the icons: 15 point system text, centered on x 270, with its baseline at y 300.
let lineText = "Drag Touchbara to Applications"
let lineFontSize: CGFloat = 15
let lineCenterX: CGFloat = 270
let lineBaselineY: CGFloat = 300

struct PictureError: Error, CustomStringConvertible {
    let description: String
}

// Returns the color for a 24-bit RGB value.
func color(_ rgb: UInt32) -> CGColor {
    CGColor(
        srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255,
        green: CGFloat((rgb >> 8) & 0xFF) / 255,
        blue: CGFloat(rgb & 0xFF) / 255,
        alpha: 1
    )
}

// Converts a height measured from the top edge of the picture to the bottom-left origin that Core Graphics uses.
func fromTop(_ distanceFromTop: CGFloat) -> CGFloat {
    pictureHeight - distanceFromTop
}

// Draws the arrow: a round-ended shaft, and an open head whose two arms meet at the tip.
func drawArrow(in context: CGContext) {
    let shaftHeight = fromTop(arrowY)
    context.setStrokeColor(color(coralRGB))
    context.setLineWidth(arrowThickness)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.move(to: CGPoint(x: arrowStartX, y: shaftHeight))
    context.addLine(to: CGPoint(x: arrowTipX, y: shaftHeight))
    context.strokePath()
    let armStartX = arrowTipX - arrowHeadWidth
    context.move(to: CGPoint(x: armStartX, y: shaftHeight + arrowHeadHalfHeight))
    context.addLine(to: CGPoint(x: arrowTipX, y: shaftHeight))
    context.addLine(to: CGPoint(x: armStartX, y: shaftHeight - arrowHeadHalfHeight))
    context.strokePath()
}

// Draws the line of text, centered on lineCenterX with its baseline at lineBaselineY. The ink color is set on the
// attributed string, because CTLineDraw takes the color from there and ignores the context's fill color.
func drawLine(in context: CGContext) {
    let font = NSFont.systemFont(ofSize: lineFontSize)
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color(inkRGB)
    ]
    let text = NSAttributedString(string: lineText, attributes: attributes)
    let line = CTLineCreateWithAttributedString(text as CFAttributedString)
    let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    context.textPosition = CGPoint(x: lineCenterX - width / 2, y: fromTop(lineBaselineY))
    CTLineDraw(line, context)
}

// Draws the picture at SCALE. The context is scaled, so every position above is in points at either density.
func makePicture(scale: CGFloat) throws -> CGImage {
    let width = Int(pictureWidth * scale)
    let height = Int(pictureHeight * scale)
    guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    else {
        throw PictureError(description: "could not make a \(width) by \(height) pixel bitmap")
    }
    context.scaleBy(x: scale, y: scale)
    context.setFillColor(color(creamRGB))
    context.fill(CGRect(x: 0, y: 0, width: pictureWidth, height: pictureHeight))
    drawArrow(in: context)
    drawLine(in: context)
    guard let image = context.makeImage() else {
        throw PictureError(description: "could not read the picture back from the bitmap")
    }
    return image
}

// Writes the picture to URL as a PNG file.
func writePNG(_ image: CGImage, to url: URL) throws {
    guard
        let destination = CGImageDestinationCreateWithURL(
            url as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        )
    else {
        throw PictureError(description: "could not open \(url.path) for writing")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        throw PictureError(description: "could not write \(url.path)")
    }
}

// Joins the 1x and 2x PNG files into one TIFF with tiffutil. The 2x file keeps its @2x name, which tiffutil uses to
// recognize the pair.
func packTIFF(oneX: URL, twoX: URL, output: URL) throws {
    let tiffutil = Process()
    tiffutil.executableURL = URL(fileURLWithPath: "/usr/bin/tiffutil")
    tiffutil.arguments = ["-cathidpicheck", oneX.path, twoX.path, "-out", output.path]
    try tiffutil.run()
    tiffutil.waitUntilExit()
    guard tiffutil.terminationStatus == 0 else {
        throw PictureError(description: "tiffutil stopped with status \(tiffutil.terminationStatus)")
    }
}

// Writes OUTPUT_FOLDER/background.tiff. The PNG files go to a scratch folder that is removed at the end, so the
// output folder receives only the TIFF.
func run() throws {
    guard CommandLine.arguments.count == 2 else {
        throw PictureError(description: "usage: swift scripts/dmg/background.swift OUTPUT_FOLDER")
    }
    let fileManager = FileManager.default
    let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    let scratch = fileManager.temporaryDirectory
        .appendingPathComponent("touchbara-picture-\(UUID().uuidString)", isDirectory: true)
    try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
    try fileManager.createDirectory(at: scratch, withIntermediateDirectories: true)
    defer { try? fileManager.removeItem(at: scratch) }
    let oneX = scratch.appendingPathComponent("background.png")
    let twoX = scratch.appendingPathComponent("background@2x.png")
    let oneXImage = try makePicture(scale: 1)
    try writePNG(oneXImage, to: oneX)
    let twoXImage = try makePicture(scale: 2)
    try writePNG(twoXImage, to: twoX)
    let output = folder.appendingPathComponent("background.tiff")
    if fileManager.fileExists(atPath: output.path) {
        try fileManager.removeItem(at: output)
    }
    try packTIFF(oneX: oneX, twoX: twoX, output: output)
    print("wrote \(output.path)")
}

do {
    try run()
} catch {
    FileHandle.standardError.write(Data("background: \(error)\n".utf8))
    exit(1)
}
