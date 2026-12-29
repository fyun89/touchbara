import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The app in front as the watcher reads it now, with its process id. The press guard needs that process id, which
/// `frontmostBundleID()` does not carry. Every watcher here is built on a private notification center with its reader
/// injected, so nothing posts on the real centers and nothing is pressed.
@MainActor
@Suite("The front app read")
struct FrontAppWatcherFrontmostAppTests {
    /// A reader the test sets to change the app in front.
    private final class Front {
        /// The app in front now, or nil when there is none.
        var app: FrontApp?
    }

    /// Builds a watcher that has not started, whose reader answers `front`. Input: the reader's source. Expected: a
    /// watcher on its own private center, with no callback wired. Why: the read needs no `start()`, so none is made.
    private func makeWatcher(_ front: Front) -> FrontAppWatcher {
        FrontAppWatcher(
            center: NotificationCenter(), ownProcessID: 100, frontmost: { front.app }, app: { _ in nil })
    }

    /// Input: a watcher whose reader answers Chrome in process 200, then a launcher that is an accessory app in process
    /// 300, then nothing. Expected: each answer as the reader gives it, with its bundle id, process and activation
    /// policy, and nil for no app. Why: the press guard reads the app in front with every fact it needs, unfiltered.
    @Test("frontmostApp reads the app in front now, with its process and policy, and filters nothing")
    func frontmostAppReadsTheAppInFront() {
        let front = Front()
        let watcher = makeWatcher(front)
        front.app = FrontApp(bundleID: "com.google.Chrome", processID: 200)
        #expect(watcher.frontmostApp() == FrontApp(bundleID: "com.google.Chrome", processID: 200))
        front.app = FrontApp(bundleID: "com.raycast.macos", processID: 300, isRegular: false)
        #expect(
            watcher.frontmostApp()
                == FrontApp(bundleID: "com.raycast.macos", processID: 300, isRegular: false),
            "an accessory app is reported as it is")
        front.app = nil
        #expect(watcher.frontmostApp() == nil, "no app in front is nil")
    }

    /// Input: a watcher whose reader answers Touchbara's own process, carrying its bundle id. Expected: the app comes
    /// back with that process id, so the guard can tell Touchbara apart from another app. Why: the bundle id alone
    /// would not tell an app with a copied bundle id from Touchbara itself.
    @Test("frontmostApp keeps the process id, so Touchbara's own process can be told apart")
    func frontmostAppKeepsTheProcess() {
        let front = Front()
        front.app = FrontApp(bundleID: "dev.touchbara.app", processID: 100)
        let watcher = makeWatcher(front)
        #expect(watcher.frontmostApp()?.processID == 100, "the own process id comes back as it is")
    }
}
