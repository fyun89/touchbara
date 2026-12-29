import Foundation

/// An exclusive flock on the lock file, held for as long as the process runs. The kernel releases it when the process
/// exits, so a crash never leaves the lock taken.
public final class SingleInstanceLock {
    private let descriptor: Int32

    private init(descriptor: Int32) {
        self.descriptor = descriptor
    }

    /// Takes the lock. Returns nil when another copy of Touchbara holds it. Throws when the lock file cannot be opened.
    public static func acquire(at url: URL = AppSupportPaths.lockFile) throws -> SingleInstanceLock? {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let descriptor = open(url.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o644)
        guard descriptor >= 0 else { throw SystemError.failed("Opening the lock file") }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            close(descriptor)
            return nil
        }
        return SingleInstanceLock(descriptor: descriptor)
    }

    deinit {
        _ = flock(descriptor, LOCK_UN)
        close(descriptor)
    }
}
