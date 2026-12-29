import Foundation

/// Reads the Applications folders off the main thread for the Hidden list. A scan lists folders and
/// opens bundles, so it runs on a detached task, and the caller gets the result back when it awaits `read()`.
public struct InstalledAppReader: Sendable {
    /// The scanner whose folders are read.
    private let scanner: InstalledAppScanner

    /// A reader for the folders of `scanner`.
    public init(scanner: InstalledAppScanner) {
        self.scanner = scanner
    }

    /// Scans the folders on a background task and returns what the scan found.
    public func read() async -> InstalledAppScan {
        let scanner = scanner
        return await Task.detached { scanner.scan() }.value
    }
}
