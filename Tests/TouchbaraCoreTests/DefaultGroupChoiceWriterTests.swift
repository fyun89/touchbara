import Foundation
import Testing

@testable import TouchbaraCore

/// The group id of the prebuilt function-keys group, the first group of a new file.
private let functionKeys = PrebuiltGroups.functionKeys.id

/// The group id of the prebuilt media-keys group, the second group of a new file.
private let mediaKeys = PrebuiltGroups.mediaKeys.id

/// The bundle id of Chrome, an app with a preset whose entry some tests save.
private let chromeID = BarViewsFixtures.chromeID

/// A run over a clean file of `document`: the owner the Default Group writes go through, the recorder that counts
/// every read and write that reaches the files, and the bytes that file started with.
private struct CleanRun {
    /// The owner of the run, which writes config.json through `update`.
    let owner: ConfigOwner
    /// The files behind the owner: the store they write over and the counters of the reads and writes.
    let files: RecordingFiles
    /// The bytes the config file held at the start of the run.
    let startBytes: Data

    /// Starts the run the way the launch flow does: the file holds `document` and the owner reads it once at its start.
    init(_ document: ConfigDocument = OwnerFixtures.baseDocument) throws {
        startBytes = try document.encoded()
        files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: startBytes]))
        owner = OwnerFixtures.owner(on: startBytes, access: files)
    }
}

/// `base` with the three fields that name the bar's views set as given: `mainView`, `secondaryGroup` and take-over.
private func viewFields(
    _ base: ConfigDocument = OwnerFixtures.baseDocument, mainView: GroupID?, secondary: GroupID? = nil,
    takeOver: Bool
) -> ConfigDocument {
    var document = base
    document.mainView = mainView
    document.secondaryGroup = secondary
    document.appViewsTakeOver = takeOver
    return document
}

/// The Default Group pick, which the checkbox of take-over and the Default Group pop-up make. App Group turns the bar's
/// own app views on and keeps the Secondary Group in `bar.mainView`. A group makes that group the Default Group for
/// every
/// app, so App Group turns off and the group shown now is kept as the Secondary Group, which App Group restores. A
/// group that is already the Default Group changes its main view only, and the Secondary Group stays where it is.
@Suite("Choosing the Default Group: App Group or one group, with the Secondary Group kept")
struct DefaultGroupChoiceWriterTests {
    /// Input: App Group (take-over on) with media keys shown, and the choice of function keys as the Default Group.
    /// Expected: `.written` in one write, the operation keeps media keys as the Secondary Group, and the document holds
    /// function keys as the main view, media keys as `secondaryGroup` and take-over off. Why: leaving App Group keeps
    /// the
    /// group shown now, so going back to App Group later returns to it.
    @Test("App Group becomes a group and keeps the group shown as the Secondary Group, in one write")
    func appGroupBecomesAGroupAndKeepsTheShownGroup() throws {
        let run = try CleanRun(viewFields(mainView: mediaKeys, takeOver: true))
        let report = DefaultGroupWriter.choose(.group(functionKeys), owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .chooseGroup(functionKeys, secondary: mediaKeys))
        #expect(run.files.writes == 1, "the three fields reach the file in one write")
        let document = run.owner.document
        #expect(document.mainView == functionKeys)
        #expect(document.secondaryGroup == mediaKeys, "the group shown now is kept for App Group")
        #expect(document.appViewsTakeOver == false)
    }

    /// Input: the Default Group is media keys with function keys kept as the Secondary Group, and the choice of coding.
    /// Expected: `.written` with the operation that sets the main view only, the document holds coding as the main
    /// view,
    /// the same Secondary Group and take-over off. Why: a change between two groups is only a new main view, so the
    /// Secondary Group the user chose is not touched.
    @Test("a group chosen after another group changes only the main view")
    func aGroupChosenAfterAnotherGroupChangesOnlyTheMainView() throws {
        var start = try BarViewsFixtures.threeGroups()
        start = viewFields(start, mainView: mediaKeys, secondary: functionKeys, takeOver: false)
        let coding = try BarViewsFixtures.groupID("coding")
        let run = try CleanRun(start)
        let report = DefaultGroupWriter.choose(.group(coding), owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .setMainView(coding))
        #expect(run.owner.document.mainView == coding)
        #expect(run.owner.document.secondaryGroup == functionKeys, "the Secondary Group is kept")
        #expect(run.owner.document.appViewsTakeOver == false)
    }

    /// Input: a group is the Default Group with media keys kept as the Secondary Group, and the choice of App Group.
    /// Expected: `.written` with the operation that restores media keys, and the document holds media keys as the main
    /// view, no stored Secondary Group and take-over on. Why: App Group shows the Secondary Group the user kept, and
    /// the
    /// stored field goes away while App Group holds the view.
    @Test("App Group comes back with the Secondary Group that was kept")
    func appGroupComesBackWithTheSecondaryGroupThatWasKept() throws {
        let run = try CleanRun(viewFields(mainView: functionKeys, secondary: mediaKeys, takeOver: false))
        let report = DefaultGroupWriter.choose(.appGroup, owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .chooseAppGroup(secondary: mediaKeys))
        #expect(run.files.writes == 1, "App Group comes back in one write")
        let document = run.owner.document
        #expect(document.mainView == mediaKeys)
        #expect(document.secondaryGroup == nil, "the stored Secondary Group is removed")
        #expect(document.appViewsTakeOver == true)
    }

    /// Input: a group is the Default Group, no Secondary Group is stored, and the first group is coding with function
    /// keys
    /// second. The choice of App Group. Expected: the operation is the App Group with function keys, the group the file
    /// names first among the prebuilt ones. Why: with no Secondary Group stored, App Group shows Function Keys when it
    /// exists, and only then the first group of the file.
    @Test("App Group with no stored Secondary Group shows Function Keys when the file has them")
    func appGroupWithNoStoredSecondaryGroupShowsFunctionKeys() throws {
        let coding = try BarViewsFixtures.codingGroup()
        let groups = [coding, PrebuiltGroups.functionKeys, PrebuiltGroups.mediaKeys]
        let run = try CleanRun(
            viewFields(ConfigDocument(groups: groups), mainView: coding.id, takeOver: false))
        let report = DefaultGroupWriter.choose(.appGroup, owner: run.owner)
        #expect(report.operation == .chooseAppGroup(secondary: functionKeys))
        #expect(run.owner.document.mainView == functionKeys)
    }

    /// Input: a group is the Default Group, no Secondary Group is stored, and the file has no Function Keys group, only
    /// coding and media keys. The choice of App Group. Expected: the operation is the App Group with coding, the first
    /// group of the file. Why: when the file has no Function Keys group, App Group falls back to the first group.
    @Test("App Group with no stored Secondary Group and no Function Keys shows the first group")
    func appGroupWithNoStoredSecondaryGroupAndNoFunctionKeysShowsTheFirstGroup() throws {
        let coding = try BarViewsFixtures.codingGroup()
        let run = try CleanRun(
            viewFields(
                ConfigDocument(groups: [coding, PrebuiltGroups.mediaKeys]), mainView: mediaKeys,
                takeOver: false))
        let report = DefaultGroupWriter.choose(.appGroup, owner: run.owner)
        #expect(report.operation == .chooseAppGroup(secondary: coding.id))
        #expect(run.owner.document.mainView == coding.id)
    }

    /// Input: a group is the Default Group and a stored Secondary Group names a group the file does not have. The
    /// choice of
    /// App Group. Expected: the operation falls back to Function Keys, the group that exists. Why: a stored id that
    /// names
    /// no group is no choice, and the fallback is the same as for an absent one.
    @Test("a stored Secondary Group that no group has falls back to Function Keys")
    func aStoredSecondaryGroupThatNoGroupHasFallsBack() throws {
        let gone = try BarViewsFixtures.groupID("ghost-group")
        let run = try CleanRun(viewFields(mainView: mediaKeys, secondary: gone, takeOver: false))
        let report = DefaultGroupWriter.choose(.appGroup, owner: run.owner)
        #expect(report.operation == .chooseAppGroup(secondary: functionKeys))
    }

    /// Input: App Group with no main view, so its Secondary Group is the first group, function keys, and media keys is
    /// then
    /// chosen as the Default Group. The hand moves media keys to the front of the groups, and App Group is chosen
    /// again.
    /// Expected: the second choice restores function keys, not the new first group, and the file holds function keys as
    /// the main view. Why: the shown group is stored when the Default Group takes the bar, so the round trip is exact
    /// even after a reorder.
    @Test("the Secondary Group survives a reorder of the groups, through the file")
    func theSecondaryGroupSurvivesAReorderOfTheGroups() throws {
        let run = try CleanRun(viewFields(mainView: nil, takeOver: true))
        let chosen = DefaultGroupWriter.choose(.group(mediaKeys), owner: run.owner)
        #expect(chosen.operation == .chooseGroup(mediaKeys, secondary: functionKeys))
        let reordered = run.owner.update { $0.groups.reverse() }
        #expect(reordered == .written, "the groups are reordered")
        let back = DefaultGroupWriter.choose(.appGroup, owner: run.owner)
        #expect(back.operation == .chooseAppGroup(secondary: functionKeys))
        let written = try #require(run.files.files.files[OwnerFixtures.fileURL])
        let reread = try #require(WarningFixtures.parsedFile(written))
        #expect(reread.config.mainView == functionKeys, "the Secondary Group is the group the user saw")
        #expect(reread.config.secondaryGroup == nil)
        #expect(reread.config.appViewsTakeOver == true)
    }

    /// Input: App Group with the three fields set, and a stray `secondaryGroup` left by an older build, with coding
    /// shown
    /// as the Secondary Group. The choice of App Group again. Expected: the operation keeps coding as the main view and
    /// removes the stray field, with take-over on. Why: while App Group holds the view the stored field is a leftover,
    /// and
    /// a Default Group write clears it without moving the Secondary Group.
    @Test("App Group chosen again clears a stray Secondary Group and keeps the Secondary Group shown")
    func appGroupChosenAgainClearsAStray() throws {
        var start = try BarViewsFixtures.threeGroups()
        start = viewFields(
            start, mainView: try BarViewsFixtures.groupID("coding"), secondary: mediaKeys, takeOver: true)
        let run = try CleanRun(start)
        let report = DefaultGroupWriter.choose(.appGroup, owner: run.owner)
        #expect(report.operation == .chooseAppGroup(secondary: try BarViewsFixtures.groupID("coding")))
        #expect(run.owner.document.mainView == (try BarViewsFixtures.groupID("coding")))
        #expect(run.owner.document.secondaryGroup == nil, "the stray is removed")
        #expect(run.owner.document.appViewsTakeOver == true)
    }

    /// Input: App Group with media keys shown and a stray `secondaryGroup` of coding, then the choice of function keys.
    /// Expected: the operation keeps media keys as the Secondary Group, not the stray coding. Why: while take-over is
    /// on the
    /// stored field is ignored, so the group shown now is the one the Default Group keeps.
    @Test("a stray Secondary Group is ignored while App Group holds the bar")
    func aStrayIsIgnoredWhileAppGroupHoldsTheBar() throws {
        var start = try BarViewsFixtures.threeGroups()
        start = viewFields(
            start, mainView: mediaKeys, secondary: try BarViewsFixtures.groupID("coding"), takeOver: true)
        let run = try CleanRun(start)
        let report = DefaultGroupWriter.choose(.group(functionKeys), owner: run.owner)
        #expect(report.operation == .chooseGroup(functionKeys, secondary: mediaKeys))
        #expect(run.owner.document.secondaryGroup == mediaKeys)
    }

    /// Input: App Group already on with function keys shown and no stray, then App Group chosen again. Expected:
    /// `.unchanged`, no read and no write. Why: a choice that changes nothing asks the owner for nothing.
    @Test("App Group chosen again with nothing to change writes nothing")
    func appGroupChosenAgainWithNothingToChangeWritesNothing() throws {
        let run = try CleanRun(viewFields(mainView: functionKeys, takeOver: true))
        let readsAtStart = run.files.reads
        let report = DefaultGroupWriter.choose(.appGroup, owner: run.owner)
        #expect(report.outcome == .unchanged)
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart)
    }

    /// Input: the Default Group is function keys with take-over off, and the choice of function keys again. Expected:
    /// `.unchanged`, with the operation that sets the main view to the group it already is. Why: choosing the group
    /// that is
    /// already the Default Group changes nothing, so nothing is read or written.
    @Test("choosing the group that is already the Default Group changes nothing")
    func choosingTheDefaultGroupAgainChangesNothing() throws {
        let run = try CleanRun(viewFields(mainView: functionKeys, takeOver: false))
        let readsAtStart = run.files.reads
        let report = DefaultGroupWriter.choose(.group(functionKeys), owner: run.owner)
        #expect(report.outcome == .unchanged)
        #expect(report.operation == .setMainView(functionKeys))
        #expect(run.files.writes == 0)
        #expect(run.files.reads == readsAtStart)
    }

    /// Input: a clean file and the choice of a group the config does not have, once with App Group on and once off.
    /// Expected: `.refused` with the message that names the group both times, no write and no read, and the document as
    /// it was. Why: the Default Group picks a group the owner's document has, and the owner is never asked otherwise.
    @Test("choosing a group the config does not have is refused in either state")
    func choosingAGroupTheConfigDoesNotHaveIsRefused() throws {
        let gone = try BarViewsFixtures.groupID("gone")
        for takeOver in [true, false] {
            let run = try CleanRun(viewFields(mainView: functionKeys, takeOver: takeOver))
            let before = run.owner.document
            let readsAtStart = run.files.reads
            let outcome = DefaultGroupWriter.choose(.group(gone), owner: run.owner).outcome
            #expect(
                outcome == .refused(message: "The config has no group 'gone' to pin as the main view."),
                "take-over \(takeOver)")
            #expect(run.files.writes == 0)
            #expect(run.files.reads == readsAtStart, "the owner was never asked")
            #expect(run.owner.document == before, "the document is exactly what it was")
        }
    }

    /// Input: a file with a value the reader warns about, App Group on with media keys shown, and the choice of
    /// function
    /// keys. Expected: `.heldInMemory(.fileHasWarnings)`, no write, the file as it was, and the document holding all
    /// three
    /// fields of the change. Why: a Default Group change the file cannot take is kept in memory as one change, so the
    /// run
    /// shows the same bar the write would give.
    @Test("a Default Group change on a file with a bad value is held in memory as one change")
    func aChangeOnAFileWithABadValueIsHeldAsOneChange() throws {
        let start = viewFields(mainView: mediaKeys, takeOver: true)
        let bytes = try OwnerFixtures.badReturnSecondsFile(start)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let outcome = DefaultGroupWriter.choose(.group(functionKeys), owner: owner).outcome
        #expect(outcome == .heldInMemory(.fileHasWarnings))
        #expect(files.writes.isEmpty)
        #expect(files.files[OwnerFixtures.fileURL] == bytes, "the file is exactly what it was")
        #expect(owner.document.mainView == functionKeys)
        #expect(owner.document.secondaryGroup == mediaKeys)
        #expect(owner.document.appViewsTakeOver == false)
    }

    /// Input: App Group with media keys shown and chrome's own entry saved as media keys, then the choice of coding as
    /// the
    /// Default Group. Expected: Chrome still shows media keys, because its own entry wins, and another app with no
    /// entry
    /// shows coding. Why: a change of the Default Group redraws at once, but an app's own choice still wins over it.
    @Test("an app's own choice still wins over a Default Group change")
    func anAppsOwnChoiceStillWinsOverADefaultGroupChange() throws {
        var start = try BarViewsFixtures.threeGroups()
        start = viewFields(start, mainView: functionKeys, takeOver: true)
        start.appMainViews[chromeID] = mediaKeys.rawValue
        let coding = try BarViewsFixtures.groupID("coding")
        let run = try CleanRun(start)
        #expect(DefaultGroupWriter.choose(.group(coding), owner: run.owner).outcome == .written)
        let chrome = BarViews(document: run.owner.document, frontBundleID: chromeID)
        #expect(chrome.main == mediaKeys, "Chrome keeps its own choice")
        let safari = BarViews(document: run.owner.document, frontBundleID: BarViewsFixtures.safariID)
        #expect(safari.main == coding, "an app with no choice of its own shows the Default Group")
        #expect(
            run.owner.document.appMainViews == start.appMainViews,
            "a Default Group change adds or drops no entry")
    }

    /// Input: App Group (take-over on) with media keys shown, and the choice of media keys, which is the group the bar
    /// already shows. Expected: `.written` in one write, with the operation that makes media keys the Default Group and
    /// keeps them as the Secondary Group, and the document holds media keys as the main view and as `secondaryGroup`,
    /// with take-over off. Why: the group shown under App Group becomes the Default Group when App Group is turned off,
    /// and it is kept as the Secondary Group for when App Group comes back.
    @Test("the group App Group shows becomes the Default Group and the Secondary Group, in one write")
    func choosingTheShownGroupUnderAppGroupKeepsItAsTheSecondaryGroup() throws {
        let run = try CleanRun(viewFields(mainView: mediaKeys, takeOver: true))
        let report = DefaultGroupWriter.choose(.group(mediaKeys), owner: run.owner)
        #expect(report.outcome == .written)
        #expect(report.operation == .chooseGroup(mediaKeys, secondary: mediaKeys))
        #expect(run.files.writes == 1, "the three fields reach the file in one write")
        let document = run.owner.document
        #expect(document.mainView == mediaKeys)
        #expect(document.secondaryGroup == mediaKeys, "the group shown is kept for App Group")
        #expect(document.appViewsTakeOver == false)
    }

    /// Input: App Group (take-over on) with a main view that names a group the owner's document lacks, so the bar
    /// shows the first group of the file, and the choice of function keys as the Default Group. Expected: `.written`,
    /// not `.refused`, with the operation that keeps function keys as the Secondary Group, and take-over off. Why: the
    /// group shown is read from the owner's document, so a stale main view never refuses the choice.
    @Test("a choice under App Group with a main view the owner lacks is written, not refused")
    func aChoiceUnderAppGroupWithAStaleMainViewIsWritten() throws {
        let gone = try BarViewsFixtures.groupID("gone")
        let run = try CleanRun(viewFields(mainView: gone, takeOver: true))
        let report = DefaultGroupWriter.choose(.group(functionKeys), owner: run.owner)
        #expect(report.outcome == .written, "a main view the owner lacks does not refuse the choice")
        #expect(report.operation == .chooseGroup(functionKeys, secondary: functionKeys))
        #expect(run.owner.document.mainView == functionKeys)
        #expect(run.owner.document.secondaryGroup == functionKeys, "the first group is the group shown")
        #expect(run.owner.document.appViewsTakeOver == false)
    }
}
