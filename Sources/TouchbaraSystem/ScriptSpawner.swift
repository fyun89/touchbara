import Darwin
import Foundation

/// What a spawn starts: the file that is run directly, the arguments it is given after its own name, the environment it
/// gets, and its working folder. A script button passes no arguments, so its request keeps the default of none.
public struct ScriptSpawnRequest: Equatable, Sendable {
    public let program: String
    public let arguments: [String]
    public let environment: [String: String]
    public let workingDirectory: String

    public init(
        program: String, environment: [String: String], workingDirectory: String, arguments: [String] = []
    ) {
        self.program = program
        self.arguments = arguments
        self.environment = environment
        self.workingDirectory = workingDirectory
    }
}

/// Why a script could not be started as its own responsible process, failing closed.
public enum ScriptSpawnError: Error, Equatable, Sendable {
    /// This process has no disclaim call, so the child would share Touchbara's permissions.
    case disclaimUnavailable
    /// The disclaim call returned this code.
    case disclaimFailed(Int32)
    /// A spawn step returned this error number: posix_spawn itself, or the setup before it. ENOEXEC means the system
    /// cannot start the file itself, as for a file with no #! line, and would start it only through a shell.
    case spawnFailed(Int32)
}

/// Starts a file as its own responsible process: the arguments the request gives, no shell, and only stdin, stdout and
/// stderr open, on /dev/null. It reports the child's exit code once.
public protocol ScriptSpawner {
    /// Starts `request`. Throws a ScriptSpawnError when no child is started. `onExit` is called once, with the
    /// child's exit code, when the child ends. It is called from a thread of its own, never from the thread that calls
    /// `spawn`, so it must be Sendable: a callback that belongs to the main actor must hop there itself.
    func spawn(_ request: ScriptSpawnRequest, onExit: @escaping @Sendable (Int32) -> Void) throws
}

/// The real spawner: posix_spawn with the disclaim attribute set by the call that macOS uses for its own responsible
/// processes.
public struct PosixScriptSpawner: ScriptSpawner {
    /// The disclaim call: it sets the flag on a spawn attribute and returns 0 when it works.
    public typealias DisclaimCall = (UnsafeMutablePointer<posix_spawnattr_t?>, Bool) -> Int32
    /// Finds the disclaim call in this process, or returns nil when this process does not have it.
    public typealias DisclaimLookup = () -> DisclaimCall?

    /// The C signature of the disclaim call.
    private typealias DisclaimFunction =
        @convention(c) (UnsafeMutablePointer<posix_spawnattr_t?>, Bool) -> Int32

    /// The descriptors a child is given, each on /dev/null with the open flags for it. No other descriptor is passed.
    private static let standardStreams: [(descriptor: Int32, flags: Int32)] = [
        (descriptor: 0, flags: O_RDONLY), (descriptor: 1, flags: O_WRONLY), (descriptor: 2, flags: O_WRONLY)
    ]

    /// Closes every descriptor of this process in the child, except the ones the file actions open.
    /// The child also starts a session of its own, so it leads its own process group: a script that
    /// signals its group, as `kill 0` does, never signals Touchbara.
    private static let flags = Int16(POSIX_SPAWN_CLOEXEC_DEFAULT) | Int16(POSIX_SPAWN_SETSID)

    private let lookupDisclaimCall: DisclaimLookup

    public init(lookupDisclaimCall: @escaping DisclaimLookup = PosixScriptSpawner.systemDisclaimCall) {
        self.lookupDisclaimCall = lookupDisclaimCall
    }

    /// Looks the disclaim call up with dlsym. Nil when this process does not have the symbol.
    public static func systemDisclaimCall() -> DisclaimCall? {
        // RTLD_DEFAULT is ((void *) -2) in <dlfcn.h>. Swift does not import that macro, so the handle is spelled out.
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
        guard let symbol = dlsym(rtldDefault, "responsibility_spawnattrs_setdisclaim") else { return nil }
        let function = unsafeBitCast(symbol, to: DisclaimFunction.self)
        return { attributes, disclaim in function(attributes, disclaim) }
    }

    /// Starts `request` as its own responsible process. The disclaim call runs before posix_spawn, and a missing or
    /// failing call throws before any child exists (fail closed). A started child reports its exit code to `onExit`
    /// from a background thread.
    public func spawn(_ request: ScriptSpawnRequest, onExit: @escaping @Sendable (Int32) -> Void) throws {
        guard let disclaim = lookupDisclaimCall() else { throw ScriptSpawnError.disclaimUnavailable }
        var attributes: posix_spawnattr_t?
        try Self.check(posix_spawnattr_init(&attributes))
        defer { posix_spawnattr_destroy(&attributes) }
        let disclaimResult = disclaim(&attributes, true)
        guard disclaimResult == 0 else { throw ScriptSpawnError.disclaimFailed(disclaimResult) }
        try Self.check(posix_spawnattr_setflags(&attributes, Self.flags))
        var actions: posix_spawn_file_actions_t?
        try Self.check(posix_spawn_file_actions_init(&actions))
        defer { posix_spawn_file_actions_destroy(&actions) }
        try Self.addStreamsAndFolder(to: &actions, request: request)
        let arguments = CStringList([request.program] + request.arguments)
        let environment = CStringList(request.environment.map { "\($0.key)=\($0.value)" })
        guard arguments.succeeded, environment.succeeded else { throw ScriptSpawnError.spawnFailed(ENOMEM) }
        var pid: pid_t = 0
        // The C copies must outlive the call: without this, the lists could be freed after their last use, before
        // posix_spawn reads them.
        let spawned = withExtendedLifetime((arguments, environment)) {
            posix_spawn(
                &pid, request.program, &actions, &attributes, arguments.pointers, environment.pointers)
        }
        try Self.check(spawned)
        Self.reportExit(of: pid, to: onExit)
    }

    /// Points descriptors 0, 1 and 2 at /dev/null, and the child's working folder at the request's.
    private static func addStreamsAndFolder(
        to actions: inout posix_spawn_file_actions_t?, request: ScriptSpawnRequest
    ) throws {
        for stream in standardStreams {
            try check(
                posix_spawn_file_actions_addopen(&actions, stream.descriptor, "/dev/null", stream.flags, 0))
        }
        try check(posix_spawn_file_actions_addchdir(&actions, request.workingDirectory))
    }

    /// Throws the error number when a spawn step failed. Zero is success.
    private static func check(_ result: Int32) throws {
        guard result == 0 else { throw ScriptSpawnError.spawnFailed(result) }
    }

    /// Waits for `pid` on a background thread, then reports its exit code once. A child that ends by a signal has no
    /// exit status, so it reports -1. A wait that fails also reports -1, so the run still ends
    /// and its button is freed rather than held forever.
    private static func reportExit(of pid: pid_t, to onExit: @escaping @Sendable (Int32) -> Void) {
        Thread.detachNewThread {
            var status: Int32 = 0
            var waited: pid_t
            repeat {
                waited = waitpid(pid, &status, 0)
            } while waited == -1 && errno == EINTR
            onExit(waited == pid ? exitCode(fromWaitStatus: status) : -1)
        }
    }

    /// The exit code in a wait status, or -1 when the child ended by a signal. These are the bits of <sys/wait.h>: a
    /// normal exit has the low seven bits clear, and its code is the next byte.
    private static func exitCode(fromWaitStatus status: Int32) -> Int32 {
        (status & 0x7f) == 0 ? (status >> 8) & 0xff : -1
    }
}

/// C copies of strings, ended by a nil entry, as posix_spawn takes its argument and environment lists. The copies are
/// freed with the value, and `succeeded` is false when one could not be copied.
private final class CStringList {
    let pointers: [UnsafeMutablePointer<CChar>?]

    init(_ strings: [String]) {
        pointers = strings.map { strdup($0) } + [nil]
    }

    var succeeded: Bool {
        !pointers.dropLast().contains { $0 == nil }
    }

    deinit {
        pointers.forEach { free($0) }
    }
}
