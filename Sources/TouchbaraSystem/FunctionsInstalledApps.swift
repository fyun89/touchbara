import Foundation
import TouchbaraCore

/// The apps the Hidden list lists from the Applications folders, and the state of the reading that finds them.
/// A reading runs off the main thread. Only the latest reading lands, so a result that comes late
/// never replaces the apps of a newer reading, and no selection or row moves on a late result, since the list keeps its
/// selection by id. The read and the clock are passed in, so the lifecycle is tested with no folder and no timer. Main
/// thread only.
public final class FunctionsInstalledApps {
    /// The apps the latest finished reading found, in the order the scan gave them.
    public private(set) var apps: [InstalledAppEntry] = []
    /// The state of the latest reading, or nil before any reading has started.
    public private(set) var reading: InstalledAppReading?
    /// Called when the apps or the state of the reading change, so the tab draws again.
    public var onChange: (() -> Void)?
    /// The bundle id of each app found, by its key (`key(for:)`), so that an app an offer opens is matched by its
    /// bundle id.
    private var bundleIDs: [String: String] = [:]
    /// The gate that lets only the latest reading's result land.
    private var latest = LatestReading()
    /// Reads the folders: the scan of the Mac's Applications folders in the app, a controlled read in a test.
    private let readFolders: @Sendable () async -> InstalledAppScan
    /// The time in seconds that the wait for "Finding apps…" is measured against.
    private let clock: () -> TimeInterval

    /// Makes the lifecycle over `read`, which reads the folders, with `clock` giving the time in seconds that the wait
    /// for "Finding apps…" is measured against.
    public init(read: @escaping @Sendable () async -> InstalledAppScan, clock: @escaping () -> TimeInterval) {
        readFolders = read
        self.clock = clock
    }

    /// The state the Apps part of the Hidden list is drawn in now.
    public var status: HiddenAppsStatus {
        InstalledAppReading.status(of: reading, now: clock())
    }

    /// Whether a reading of the folders is still going, which keeps "No matches" back until it ends.
    public var isReading: Bool {
        InstalledAppReading.isRunning(reading)
    }

    /// The bundle id of the app at `path`, or nil when no reading found an app with a bundle id there. The path is
    /// resolved of its links first, since the scan lists each app at its resolved path, so an offer that opens an app
    /// through a link finds the app's id.
    public func bundleID(ofApp path: String) -> String? {
        bundleIDs[Self.key(for: path)]
    }

    /// Starts a reading of the folders. The list is drawn again once the "Finding apps…" wait has passed, in case the
    /// reading is still going, and again when the reading ends. The returned task ends when the result of this reading
    /// has been taken or dropped. The app does not need it.
    @discardableResult
    public func startReading() -> Task<Void, Never> {
        let number = latest.begin()
        reading = .inProgress(startedAt: clock())
        onChange?()
        DispatchQueue.main.asyncAfter(deadline: .now() + InstalledAppReading.findingDelay) { [weak self] in
            guard let self, self.latest.accepts(number) else { return }
            self.onChange?()
        }
        let readFolders = readFolders
        return Task { @MainActor [weak self] in
            let scan = await readFolders()
            guard let self, self.latest.accepts(number) else { return }
            self.finish(scan)
        }
    }

    /// Takes the result of the reading that is still the latest one.
    private func finish(_ scan: InstalledAppScan) {
        apps = scan.apps
        bundleIDs = Dictionary(
            scan.apps.compactMap { app in app.bundleID.map { (Self.key(for: app.path), $0) } },
            uniquingKeysWith: { first, _ in first })
        reading = .finished(allFoldersUnreadable: scan.noFolderCanBeRead)
        onChange?()
    }

    /// The key a path is matched by: its resolved path, standardized, so that a link and the app it points to make
    /// one key, and "." and ".." parts do not make two keys of one app. The Hidden list matches its offers and its
    /// installed apps by this same key, so one rule serves both.
    public static func key(for path: String) -> String {
        URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
    }

    /// The lifecycle that reads the folders of the Mac: /Applications, the user's Applications folder and
    /// /System/Applications, with the system clock for the wait.
    public static func standard() -> FunctionsInstalledApps {
        let roots = InstalledAppScanner.standardRoots(home: FileManager.default.homeDirectoryForCurrentUser)
        let reader = InstalledAppReader(scanner: InstalledAppScanner(roots: roots))
        return FunctionsInstalledApps(
            read: { await reader.read() },
            clock: { ProcessInfo.processInfo.systemUptime })
    }
}
