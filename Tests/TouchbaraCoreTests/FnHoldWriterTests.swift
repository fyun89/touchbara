import Foundation
import Testing

@testable import TouchbaraCore

/// The group id of the prebuilt function-keys group, the default choice of holding fn.
private let functionKeys = PrebuiltGroups.functionKeys.id

/// The group id of the prebuilt media-keys group, a group a choice can name.
private let mediaKeys = PrebuiltGroups.mediaKeys.id

/// A run over a clean file of `document`: the owner the holding-fn writes go through, the recorder that
/// counts every read and write that reaches the files, and the bytes that file started with.
private struct CleanRun {
    /// The owner of the run, which writes config.json through `update`.
    let owner: ConfigOwner
    /// The files behind the owner: the store they write over and the counters of the reads and writes.
    let files: RecordingFiles
    /// The bytes the config file held at the start of the run.
    let startBytes: Data

    /// Starts the run the way the launch flow does: the file holds `document` and the owner reads it once at
    /// its start.
    init(_ document: ConfigDocument = OwnerFixtures.baseDocument) throws {
        startBytes = try document.encoded()
        files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: startBytes]))
        owner = OwnerFixtures.owner(on: startBytes, access: files)
    }
}

/// The clean document of `choice` held for holding fn, and nothing else changed.
private func documentHolding(_ choice: FnHoldChoice) -> ConfigDocument {
    var document = OwnerFixtures.baseDocument
    document.fnHold = choice
    return document
}

@Suite("The choice that holding fn shows, written through the config owner")
struct FnHoldWriterTests {
    // Input: a clean file and a choice of media keys. Expected: written, with the operation that sets it, one
    // write to config.json, and the file reads back with that choice. Why: a group chosen for holding fn is
    // an ordinary update, so it reaches the file like any other change.
    @Test("a group chosen for holding fn is written to the file")
    func aGroupIsWritten() throws {
        let run = try CleanRun()
        let report = FnHoldWriter.choose(.group(mediaKeys), owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .set(.group(mediaKeys)))
        #expect(OwnerFixtures.writtenNames(run.files.files) == ["config.json"])
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        #expect(ConfigParser.parse(written) == .document(run.owner.document))
        #expect(run.owner.document.fnHold == .group(mediaKeys))
    }

    // Input: a file that names media keys, and a choice of Function Keys, which is the default. Expected:
    // written, the file no longer names the key, and it reads back as the default choice. Why: the default is
    // not written, so the file leaves the key out as a file with the default does.
    @Test("Function Keys is stored as the default, so the file leaves the key out")
    func functionKeysIsStoredAsTheDefault() throws {
        let run = try CleanRun(documentHolding(.group(mediaKeys)))
        #expect(FnHoldWriter.choose(.group(functionKeys), owner: run.owner).outcome == .written)
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        #expect(written.range(of: Data("fnHold".utf8)) == nil, "the default is not written")
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.fnHold == ConfigDocument.defaultFnHold)
    }

    // Input: a clean file and a choice of the next group. Expected: written, and the file reads back as the
    // next-group choice. Why: the next-group choice is stored as its word, so it survives a reload.
    @Test("the next group is written as its word")
    func theNextGroupIsWritten() throws {
        let run = try CleanRun()
        #expect(FnHoldWriter.choose(.nextGroup, owner: run.owner).outcome == .written)
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.fnHold == .nextGroup)
        #expect(run.owner.document.fnHold == .nextGroup)
    }

    // Input: a clean file and a group the config does not have. Expected: refused with a message that names
    // the id, no write, no read, and the document exactly as it was. Why: the writer refuses the group before
    // the owner is asked, so the file never holds a choice the bar cannot show.
    @Test("a group the config does not have is refused before the owner is asked")
    func aMissingGroupIsRefused() throws {
        let run = try CleanRun()
        let gone = try BarViewsFixtures.groupID("gone")
        let before = run.owner.document
        let readsAtStart = run.files.reads
        let outcome = FnHoldWriter.choose(.group(gone), owner: run.owner).outcome
        #expect(outcome == .refused(message: "The config has no group 'gone' to show while fn is held."))
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart, "the owner was never asked")
        #expect(run.owner.document == before, "the document is exactly what it was")
    }

    // Input: a file that already holds media keys, and a choice of media keys. Expected: unchanged, with no
    // read and no write after the start. Why: a choice that is already set changes nothing, so nothing is
    // read or written for it.
    @Test("a choice that is already set writes nothing")
    func aChoiceAlreadySetWritesNothing() throws {
        let run = try CleanRun(documentHolding(.group(mediaKeys)))
        let readsAtStart = run.files.reads
        #expect(FnHoldWriter.choose(.group(mediaKeys), owner: run.owner).outcome == .unchanged)
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart, "no read was made for the unchanged choice")
    }

    // Input: a file whose bar.returnSeconds is 3, a value the reader warns about, and a choice of media keys.
    // Expected: held in memory for the file's warnings, the file exactly as it was, and the document holding
    // the choice. Why: the owner never writes over a value it was warned about, so the choice stays in memory
    // for a later write.
    @Test("a choice on a file with a bad value is held in memory")
    func aChoiceOnAFileWithABadValueIsHeldInMemory() throws {
        let bytes = try OwnerFixtures.badReturnSecondsFile(OwnerFixtures.baseDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let outcome = FnHoldWriter.choose(.group(mediaKeys), owner: owner).outcome
        #expect(outcome == .heldInMemory(.fileHasWarnings))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the file is exactly what it was")
        #expect(owner.document.fnHold == .group(mediaKeys), "the choice is kept in memory")
    }

    // Input: a clean file and a choice of media keys. Expected: the document differs from the one before only
    // in the choice. Why: the operation names only the choice, so no other field of the document moves.
    @Test("a choice changes no field of the document but its own")
    func aChoiceChangesNoOtherField() throws {
        let run = try CleanRun()
        let before = run.owner.document
        #expect(FnHoldWriter.choose(.group(mediaKeys), owner: run.owner).outcome == .written)
        var expected = before
        expected.fnHold = .group(mediaKeys)
        #expect(run.owner.document == expected)
    }

    // Input: a running config, and the operation that sets media keys under each outcome in turn, then the
    // leave operation. Expected: the running config takes the choice for written and held in memory, and is
    // unchanged for refused, unchanged and the leave operation. Why: the run takes a change the owner took,
    // and no other.
    @Test("the running config takes the choice only when the owner took it")
    func theRunningConfigTakesTheChoiceOnlyWhenTheOwnerTookIt() {
        let running = OwnerFixtures.baseDocument
        var expected = running
        expected.fnHold = .group(mediaKeys)
        let set = FnHoldOperation.set(.group(mediaKeys))
        let held: ConfigUpdateOutcome = .heldInMemory(.fileHasWarnings)
        let refused: ConfigUpdateOutcome = .refused(message: "no")
        #expect(FnHoldAdoption.running(running, operation: set, outcome: .written) == expected)
        #expect(FnHoldAdoption.running(running, operation: set, outcome: held) == expected)
        #expect(FnHoldAdoption.running(running, operation: set, outcome: .unchanged) == running)
        #expect(FnHoldAdoption.running(running, operation: set, outcome: refused) == running)
        #expect(FnHoldAdoption.running(running, operation: .leave, outcome: .written) == running)
    }
}
