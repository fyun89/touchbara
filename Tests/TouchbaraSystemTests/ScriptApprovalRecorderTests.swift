import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Add or OK records the approval of the file the sheet shows. The file is read and hashed off the
/// main thread, and the approval is written on the main actor, through the store. Only a Run Script button records one.
@MainActor
@Suite("Add or OK records the approval")
struct ScriptApprovalRecorderTests {
    /// Input: an executable script, Add or OK for a Run Script button, and the switch off. Expected: the approval of
    /// that path holds the file's SHA-256, its size, and the switch is left off. Why: Add or OK approves the file as
    /// it is now, and approving a script never turns the switch on.
    @Test("Add or OK approves the file's contents and leaves the switch alone")
    func approvesTheFileAndLeavesTheSwitch() async throws {
        try await withScratchFolder { folder in
            let contents = "#!/bin/sh\necho approved\n"
            let script = try writeScript(contents, named: "deploy.sh", in: folder)
            let store = makeStore(enabled: false)
            let recorder = ScriptApprovalRecorder(inspector: ScriptFileInspector(), store: store)
            let approval = await approve(recorder, type: .runScript, path: script.path)
            let expectedHash = try ScriptFileInspector.sha256Hex(of: script)
            #expect(approval?.sha256 == expectedHash)
            #expect(approval?.size == Int64(contents.utf8.count))
            #expect(store.approval(forPath: script.path) == approval)
            #expect(store.scriptButtonsEnabled == false)
        }
    }

    /// Input: an executable script read through an inspector whose hash records the thread it runs on. Expected: the
    /// hash runs once, and not on the main thread. Why: a large or slow file must not hold the main actor
    /// while it is read.
    @Test("the file is hashed off the main thread, once")
    func hashIsOffTheMainThread() async throws {
        try await withScratchFolder { folder in
            let script = try writeScript("#!/bin/sh\n", named: "deploy.sh", in: folder)
            let threads = ThreadRecord()
            let inspector = ScriptFileInspector(hasher: { @Sendable handle in
                threads.record(isMain: Thread.isMainThread)
                return try ScriptFileInspector.sha256Hex(readingFrom: handle)
            })
            let recorder = ScriptApprovalRecorder(inspector: inspector, store: makeStore(enabled: true))
            _ = await approve(recorder, type: .runScript, path: script.path)
            #expect(threads.values == [false])
        }
    }

    /// Input: a file that is not executable, for a Run Script button. Expected: no approval, and nothing is written to
    /// the store. Why: a file the bar could not run is never approved (fail closed).
    @Test("a file that cannot run is not approved and nothing is written")
    func notExecutableFileIsNotApproved() async throws {
        try await withScratchFolder { folder in
            let script = try writeScript("#!/bin/sh\n", named: "deploy.sh", in: folder, mode: 0o644)
            let store = makeStore(enabled: true)
            let recorder = ScriptApprovalRecorder(inspector: ScriptFileInspector(), store: store)
            let approval = await approve(recorder, type: .runScript, path: script.path)
            #expect(approval == nil)
            #expect(store.approval(forPath: script.path) == nil)
        }
    }

    /// Input: a web button's Add or OK, with a path given. Expected: no approval, and the file is never read. Why: only
    /// a Run Script button approves a script, so no other kind reads or records anything.
    @Test("another kind of button reads and records nothing")
    func otherKindReadsNothing() async throws {
        try await withScratchFolder { folder in
            let script = try writeScript("#!/bin/sh\n", named: "deploy.sh", in: folder)
            let threads = ThreadRecord()
            let inspector = ScriptFileInspector(hasher: { @Sendable handle in
                threads.record(isMain: Thread.isMainThread)
                return try ScriptFileInspector.sha256Hex(readingFrom: handle)
            })
            let store = makeStore(enabled: true)
            let recorder = ScriptApprovalRecorder(inspector: inspector, store: store)
            let approval = await approve(recorder, type: .openWebsite, path: script.path)
            #expect(approval == nil)
            #expect(threads.values.isEmpty)
            #expect(store.approval(forPath: script.path) == nil)
        }
    }

    /// Input: an executable script, Add or OK for a Run Script button, and a Cancel that closes the sheet while
    /// the file is read, so the sheet is no longer open when the read ends. Expected: no approval, nothing is written
    /// to the store, and the switch is left off. Why: only a sheet still waiting for Add or OK approves a
    /// file, so a Cancel during the read changes nothing.
    @Test("a Cancel during the read records no approval")
    func cancelDuringTheReadRecordsNothing() async throws {
        try await withScratchFolder { folder in
            let script = try writeScript("#!/bin/sh\necho cancelled\n", named: "deploy.sh", in: folder)
            let sheet = FakeSheet()
            let inspector = ScriptFileInspector(hasher: { @Sendable handle in
                sheet.close()
                return try ScriptFileInspector.sha256Hex(readingFrom: handle)
            })
            let store = makeStore(enabled: false)
            let recorder = ScriptApprovalRecorder(inspector: inspector, store: store)
            let approval = await approve(
                recorder, type: .runScript, path: script.path, isStillWanted: { sheet.isOpen })
            #expect(approval == nil)
            #expect(store.approval(forPath: script.path) == nil)
            #expect(store.scriptButtonsEnabled == false)
        }
    }

    /// Runs one Add or OK and returns the approval it reports on the main actor. The sheet is still open unless a test
    /// passes `isStillWanted` to say otherwise.
    private func approve(
        _ recorder: ScriptApprovalRecorder, type: ButtonType, path: String,
        isStillWanted: @escaping @MainActor () -> Bool = { true }
    ) async -> ScriptApproval? {
        await withCheckedContinuation { continuation in
            recorder.approve(type: type, path: path, isStillWanted: isStillWanted) { approval in
                continuation.resume(returning: approval)
            }
        }
    }
}

/// Stands for the button sheet in a test: it is open until a test closes it, from any thread.
private final class FakeSheet: @unchecked Sendable {
    private let lock = NSLock()
    private var open = true

    var isOpen: Bool {
        lock.lock()
        defer { lock.unlock() }
        return open
    }

    func close() {
        lock.lock()
        defer { lock.unlock() }
        open = false
    }
}

/// Records whether each hash ran on the main thread, from the thread that runs the hash.
private final class ThreadRecord: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [Bool] = []

    var values: [Bool] {
        lock.lock()
        defer { lock.unlock() }
        return recorded
    }

    func record(isMain: Bool) {
        lock.lock()
        defer { lock.unlock() }
        recorded.append(isMain)
    }
}
