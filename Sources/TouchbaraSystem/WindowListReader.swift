import CoreGraphics
import Foundation
import TouchbaraCore

/// Reads the windows on screen from the window server. Only the owner's process id and name, the layer, the bounds and
/// the window number of each window are kept, and the window server gives those without any permission. Window titles
/// are never read. A window with alpha 0 is fully transparent and is skipped; a window with no alpha value counts as
/// visible. The mini screen read also keeps the live opacity and sharing state of each window.
public enum WindowListReader {
    /// The windows on screen now. The list is empty when the window server gives none.
    public static func onScreenWindows() -> [OnScreenWindow] {
        windows(from: currentEntries())
    }

    /// The windows on screen now, front to back, each with the opacity and sharing state the mini screen's covering rule
    /// reads. The list is empty when the window server gives none.
    public static func miniScreenReads() -> [MiniScreenWindowRead] {
        reads(from: currentEntries())
    }

    /// The windows in `entries`. An entry without a whole-number owner, a layer and readable bounds is skipped, and so
    /// is one that is fully transparent.
    static func windows(from entries: [[String: Any]]) -> [OnScreenWindow] {
        reads(from: entries).map(\.window)
    }

    /// The window reads in `entries`, with the same skips as `windows(from:)`.
    static func reads(from entries: [[String: Any]]) -> [MiniScreenWindowRead] {
        entries.compactMap { read(from: $0) }
    }

    /// The window server's entries for the windows on screen, or none when it gives no list.
    private static func currentEntries() -> [[String: Any]] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        return CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
    }

    private static func read(from entry: [String: Any]) -> MiniScreenWindowRead? {
        guard let owner = entry[kCGWindowOwnerPID as String] as? Int,
            let ownerPID = pid_t(exactly: owner),
            let layer = entry[kCGWindowLayer as String] as? Int,
            let boundsEntry = entry[kCGWindowBounds as String] as? [String: Any],
            let bounds = CGRect(dictionaryRepresentation: boundsEntry as CFDictionary),
            !isTransparent(entry)
        else {
            return nil
        }
        let ownerName = entry[kCGWindowOwnerName as String] as? String
        let windowNumber = (entry[kCGWindowNumber as String] as? Int).flatMap { CGWindowID(exactly: $0) }
        let window = OnScreenWindow(
            ownerPID: ownerPID, ownerName: ownerName, layer: layer, bounds: bounds, windowNumber: windowNumber
        )
        return MiniScreenWindowRead(
            window: window, alpha: alpha(of: entry),
            sharingState: entry[kCGWindowSharingState as String] as? Int)
    }

    /// The window's alpha, or nil when the window server does not give one.
    private static func alpha(of entry: [String: Any]) -> Double? {
        entry[kCGWindowAlpha as String] as? Double
    }

    /// True when the window server reports alpha 0. A window with no alpha value counts as visible. This drop is
    /// list membership for every feature that reads the windows: a window at alpha 0 is absent from both the list and
    /// the mini screen read. The mini screen's covering threshold is a separate rule, `MiniScreenStacking.minimumCoveringAlpha`,
    /// and it judges only the windows that were read.
    private static func isTransparent(_ entry: [String: Any]) -> Bool {
        guard let value = alpha(of: entry) else { return false }
        return value <= 0
    }
}
