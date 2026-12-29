// Packs the app icon into an .icns file. Run from the repository root:
//   swift scripts/make_icon.swift assets/AppIcon.svg assets/AppIcon.icns
// NSImage draws the SVG on Apple's macOS icon grid: the tile is 824 of 1024 points, centred, and everything
// outside it stays transparent. iconutil packs the iconset. qlmanage is not used, because it fills the corners white.
import AppKit
import Foundation

/// The side of the square grid each icon is drawn on, in points. The pixel size of each file scales this grid.
let gridSide: CGFloat = 1024

/// The side of the tile on the grid. Apple's macOS icon grid leaves 100 points of margin on each side.
let tileSide: CGFloat = 824

/// Each file of the iconset with the pixel side it holds. iconutil needs these exact names.
let iconsetFiles: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

/// A failure with the message to show, so that the script ends with the reason.
struct ScriptError: LocalizedError {
    let message: String

    var errorDescription: String? { message }
}

/// A PNG of `logo` on a transparent square of `pixels` pixels, with the tile centred on the grid.
func renderPNG(of logo: NSImage, pixels: Int) throws -> Data {
    guard
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 32),
        let context = NSGraphicsContext(bitmapImageRep: rep)
    else {
        throw ScriptError(message: "could not create a \(pixels) pixel bitmap")
    }
    rep.size = NSSize(width: pixels, height: pixels)
    let scale = CGFloat(pixels) / gridSide
    let margin = (gridSide - tileSide) / 2 * scale
    let tile = NSRect(x: margin, y: margin, width: tileSide * scale, height: tileSide * scale)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    logo.draw(in: tile, from: .zero, operation: .sourceOver, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw ScriptError(message: "could not encode the \(pixels) pixel PNG")
    }
    return png
}

/// Renders the iconset of `svg` into a temporary folder, packs it into `icns`, and removes the folder.
func makeIcon(svg: URL, icns: URL) throws {
    guard let logo = NSImage(contentsOf: svg) else {
        throw ScriptError(message: "could not read \(svg.path) as an image")
    }
    let fileManager = FileManager.default
    let scratch = fileManager.temporaryDirectory.appendingPathComponent("touchbara-icon-\(UUID().uuidString)")
    defer { try? fileManager.removeItem(at: scratch) }
    let iconset = scratch.appendingPathComponent("AppIcon.iconset")
    try fileManager.createDirectory(at: iconset, withIntermediateDirectories: true)
    for entry in iconsetFiles {
        let png = try renderPNG(of: logo, pixels: entry.pixels)
        try png.write(to: iconset.appendingPathComponent(entry.name))
    }
    try packIconset(iconset, into: icns)
}

/// Runs iconutil, which ships with macOS, to pack an iconset folder into an .icns file.
func packIconset(_ iconset: URL, into icns: URL) throws {
    let tool = Process()
    tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    tool.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
    try tool.run()
    tool.waitUntilExit()
    guard tool.terminationStatus == 0 else {
        throw ScriptError(message: "iconutil failed with status \(tool.terminationStatus)")
    }
}

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write(
        Data("usage: swift scripts/make_icon.swift <AppIcon.svg> <AppIcon.icns>\n".utf8))
    exit(2)
}
do {
    try makeIcon(svg: URL(fileURLWithPath: arguments[1]), icns: URL(fileURLWithPath: arguments[2]))
    print("wrote \(arguments[2])")
} catch {
    FileHandle.standardError.write(Data("make_icon failed: \(error.localizedDescription)\n".utf8))
    exit(1)
}
