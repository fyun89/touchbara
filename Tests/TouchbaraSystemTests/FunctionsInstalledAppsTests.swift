import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Parks the reads of one `FunctionsInstalledApps` until the test answers them, so a test decides which reading ends
/// first and when, with no timer. Reads are numbered from 1 in the order they arrive. A read the test has
/// answered returns its answer at once, and a read with no answer waits until `answer(_:with:)` gives it one.
actor ReadScript {
    /// The number of reads that have arrived so far.
    private var arrived = 0
    /// The answers given to reads that had not arrived yet, keyed by read number.
    private var answers: [Int: InstalledAppScan]
    /// The reads waiting for their answer, keyed by read number.
    private var waiting: [Int: CheckedContinuation<InstalledAppScan, Never>] = [:]
    /// The tests waiting until a number of reads has arrived.
    private var arrivalWaiters: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []

    /// A script that answers the reads in `answers`, keyed by read number, at once, and parks every other read.
    init(answers: [Int: InstalledAppScan] = [:]) {
        self.answers = answers
    }

    /// One read of the folders: it returns its answer, or waits until the test gives one.
    func read() async -> InstalledAppScan {
        arrived += 1
        let number = arrived
        resumeArrivalWaiters()
        if let answer = answers.removeValue(forKey: number) {
            return answer
        }
        return await withCheckedContinuation { waiting[number] = $0 }
    }

    /// Returns once `count` reads have arrived. A read is parked in the same actor turn that counts its arrival, so
    /// `answer(_:with:)` finds it waiting once this returns.
    func waitForArrivals(_ count: Int) async {
        guard arrived < count else { return }
        await withCheckedContinuation { arrivalWaiters.append((count: count, continuation: $0)) }
    }

    /// Gives read `number` its answer: a read that waits returns it now, and a read that has not arrived returns it
    /// when it arrives.
    func answer(_ number: Int, with scan: InstalledAppScan) {
        if let continuation = waiting.removeValue(forKey: number) {
            continuation.resume(returning: scan)
        } else {
            answers[number] = scan
        }
    }

    /// Resumes the tests whose number of arrivals has been reached.
    private func resumeArrivalWaiters() {
        let reached = arrivalWaiters.filter { $0.count <= arrived }
        arrivalWaiters.removeAll { $0.count <= arrived }
        for waiter in reached {
            waiter.continuation.resume()
        }
    }
}

/// The reading of the Applications folders as the Hidden list keeps it: the apps of the latest reading, the state of
/// that reading, and the bundle ids the offers look up. Each test gives the reads from a `ReadScript` and
/// moves the clock itself, so no folder is read and no timer decides anything.
@Suite("Installed app reading lifecycle")
@MainActor
struct FunctionsInstalledAppsTests {
    /// Input: a reading that is still going when a newer reading begins, and the newer one, which finishes first with
    /// "Beta". Expected: the apps stay "Beta" when the older reading finishes late with "Alpha", and its result is
    /// dropped. Why: a slow read of the folders must never replace the apps of a newer read.
    @Test("a superseded reading that finishes late never replaces the apps of the newer reading")
    func supersededLateResultIsDropped() async {
        let script = ReadScript(answers: [2: scan(["Beta"])])
        let apps = FunctionsInstalledApps(read: { await script.read() }, clock: { 0 })
        let older = apps.startReading()
        await script.waitForArrivals(1)
        let newer = apps.startReading()
        await newer.value
        #expect(apps.apps.map(\.name) == ["Beta"])
        await script.answer(1, with: scan(["Alpha"]))
        await older.value
        #expect(apps.apps.map(\.name) == ["Beta"])
        #expect(apps.reading == .finished(allFoldersUnreadable: false))
    }

    /// Input: a reading still going on a clock that reads 10 seconds when it starts, and the clock moved to 10.49 and
    /// then to 10.5 seconds before the reading ends with "Alpha". Expected: the status is ready at 10.49 seconds and
    /// finding at 10.5 seconds, which is the 0.5 second wait, and the status is ready again once the reading
    /// ends and the apps are "Alpha". Why: the wait is measured on the injected clock, so no timer is needed.
    @Test("the Finding apps wait is measured on the injected clock and ends with the reading")
    func findingWaitUsesTheInjectedClock() async {
        var now: TimeInterval = 10
        let script = ReadScript()
        let apps = FunctionsInstalledApps(read: { await script.read() }, clock: { now })
        let reading = apps.startReading()
        await script.waitForArrivals(1)
        now = 10.49
        #expect(apps.status == .ready)
        now = 10.5
        #expect(apps.status == .finding)
        #expect(apps.isReading)
        await script.answer(1, with: scan(["Alpha"]))
        await reading.value
        #expect(apps.status == .ready)
        #expect(apps.isReading == false)
        #expect(apps.apps.map(\.name) == ["Alpha"])
    }

    /// Input: a reading whose scan finds no folder it can read, and which lists no app. Expected: the reading ends
    /// unreadable with no apps, the status is unreadable, and no reading is still going. Why: the Apps part reports
    /// that the folders cannot be read only when none of them can be, and the report must reach the tab.
    @Test("a reading that finds no folder it can read is reported as unreadable, with no apps")
    func unreadableReadingIsReported() async {
        let unreadable = InstalledAppScan(
            apps: [], unreadableRoots: ["/fixtures/Locked"], readableFolderCount: 0)
        let script = ReadScript(answers: [1: unreadable])
        let apps = FunctionsInstalledApps(read: { await script.read() }, clock: { 0 })
        await apps.startReading().value
        #expect(apps.reading == .finished(allFoldersUnreadable: true))
        #expect(apps.status == .unreadable)
        #expect(apps.apps.isEmpty)
        #expect(apps.isReading == false)
    }

    /// Input: an app bundle, a link to it in another folder, and a scan that lists the app at the path its bundle
    /// resolves to, with the bundle id "com.example.demo". Expected: the bundle id is found for the link's path,
    /// as an offer that opens the app through the link asks for it, and for the app's own path, while a path with
    /// no app gives nil. Why: the scan lists an app at its resolved path, so the lookup resolves the offer's path
    /// the same way before it matches the id. Without that, an offer that is a link, such as the built-in Safari
    /// offer, would not find the id of the app it opens.
    @Test(
        "the bundle id of an app is found through a link to it, since the scan lists the app at its resolved path"
    )
    func bundleIDIsFoundThroughALink() async throws {
        let folder = try makeTemporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = folder.appending(path: "Apps/Demo.app")
        let link = folder.appending(path: "Offers/Demo.app")
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: app)
        let listed = InstalledAppEntry(
            name: "Demo", path: app.resolvingSymlinksInPath().path, bundleID: "com.example.demo")
        let script = ReadScript(answers: [
            1: InstalledAppScan(apps: [listed], unreadableRoots: [], readableFolderCount: 1)
        ])
        let apps = FunctionsInstalledApps(read: { await script.read() }, clock: { 0 })
        await apps.startReading().value
        #expect(apps.bundleID(ofApp: link.path) == "com.example.demo")
        #expect(apps.bundleID(ofApp: app.path) == "com.example.demo")
        #expect(apps.bundleID(ofApp: folder.appending(path: "Missing/Gone.app").path) == nil)
    }

    /// The scan a test gives: one app for each name, at a fixture path that no test reads.
    private func scan(_ names: [String]) -> InstalledAppScan {
        InstalledAppScan(
            apps: names.map { InstalledAppEntry(name: $0, path: "/fixtures/\($0).app", bundleID: nil) },
            unreadableRoots: [], readableFolderCount: 1)
    }

    /// A fresh temporary folder for one test, with a unique name, which the test removes when it ends.
    private func makeTemporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(
            path: "touchbara-lifecycle-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}
