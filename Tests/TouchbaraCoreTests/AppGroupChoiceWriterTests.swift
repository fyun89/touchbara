import Testing

@testable import TouchbaraCore

private typealias Fixtures = AppGroupChoiceFixtures

/// The rule that saves a pin and the writers that choose a group for the bar refuse a copy the choice may not take. The
/// refusal comes before the owner is asked, so nothing is read or written for it, and it names the copy's app. A copy
/// that holds only buttons that press from anywhere is taken as before.
@Suite("Writers refuse a copy the choice may not take")
struct AppGroupChoiceWriterTests {
    /// A run over a file that holds `document`: the owner the writers write through, and the counters of the file.
    private struct Run {
        /// The owner of the run, which writes config.json through `update`.
        let owner: ConfigOwner
        /// The file behind the owner, whose counters show whether a write reached it.
        let files: RecordingFiles

        /// Starts the run on `document`, with the owner reading the file once at its start.
        init(_ document: ConfigDocument) throws {
            let bytes = try document.encoded()
            files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
            owner = OwnerFixtures.owner(on: bytes, access: files)
        }
    }

    /// The copy of Chrome, holding one of Chrome's own buttons, so Chrome's buttons work only while Chrome is in front.
    private func chromeCopy() throws -> BarGroup {
        Fixtures.chromeCopy([try Fixtures.chromeButton()])
    }

    /// Input: Chrome's copy is the first group and media keys is the main view, with Safari's normal view on the app
    /// view. Expected: the rule saves nothing for Safari, and leaves the choice as it is. Why: a copy of Chrome may not
    /// be the choice of Safari.
    @Test("the rule saves no copy of another app as this app's choice")
    func theRuleSavesNoOtherAppsCopy() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys)
        let operation = AppChoiceRule.operation(for: chrome.id, bundleID: Fixtures.safariID, in: document)
        #expect(operation == .leave)
    }

    /// Input: the same file, with Chrome's copy pinned for Chrome, and media keys pinned for Safari. Expected: both
    /// pins are saved as before. Why: a copy may be pinned for its own app, and an ordinary group for any app.
    @Test("the rule still saves a copy for its own app, and a plain group for any app")
    func theRuleSavesWhatMayBeSaved() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys)
        let copyPin = AppChoiceRule.operation(for: chrome.id, bundleID: Fixtures.chromeID, in: document)
        #expect(copyPin == .save(chrome.id))
        let plainPin = AppChoiceRule.operation(
            for: Fixtures.mediaKeys, bundleID: Fixtures.safariID, in: document)
        #expect(plainPin == .save(Fixtures.mediaKeys))
    }

    /// Input: the bar pin of Chrome's copy with Safari in front, on a file that holds the copy. Expected: the writer
    /// refuses with the words that name Chrome, writes nothing, and holds no pin for Safari. Why: nothing is saved
    /// for a pin the rule refuses, and the reason is the one the greyed pin shows.
    @Test("the bar pin of a copy with another app in front saves nothing and gives the reason")
    func thePinOfAnotherAppsCopyIsRefused() throws {
        let chrome = try chromeCopy()
        let run = try Run(ConfigDocument(groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys))
        let report = PinWriter.pin(chrome.id, appKey: Fixtures.safariID, owner: run.owner)
        #expect(report.outcome == .refused(message: "Used only with Chrome"))
        #expect(report.operation == .leave)
        #expect(run.files.writes == 0, "nothing is written")
        #expect(run.owner.document.appMainViews[Fixtures.safariID] == nil, "no pin is held for Safari")
    }

    /// Input: the bar pin of Chrome's copy with Chrome in front. Expected: the pin is written for Chrome. Why: the copy
    /// may be pinned for the app it carries.
    @Test("the bar pin of a copy with its own app in front is written")
    func thePinOfTheCopysOwnAppIsWritten() throws {
        let chrome = try chromeCopy()
        let run = try Run(ConfigDocument(groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys))
        let report = PinWriter.pin(chrome.id, appKey: Fixtures.chromeID, owner: run.owner)
        #expect(report.outcome == .written)
        #expect(run.owner.document.appMainViews[Fixtures.chromeID] == chrome.id.rawValue)
    }

    /// Input: Chrome's copy is chosen as the Default Group, with App Group off. Expected: the writer refuses with the
    /// words that name Chrome, writes nothing, and the Default Group stays media keys. Why: a copy with a button that
    /// presses for Chrome is no bar-wide choice.
    @Test("the Default Group does not take a copy that holds a button pressing for its app")
    func theDefaultGroupRefusesACopy() throws {
        let chrome = try chromeCopy()
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys, appViewsTakeOver: false)
        let run = try Run(document)
        let report = DefaultGroupWriter.choose(.group(chrome.id), owner: run.owner)
        #expect(report.outcome == .refused(message: "Used only with Chrome"))
        #expect(run.files.writes == 0, "nothing is written")
        #expect(run.owner.document.mainView == Fixtures.mediaKeys, "the Default Group is as it was")
    }

    /// Input: Chrome's copy is set as the whole bar's main view. Expected: the writer refuses with the words that name
    /// Chrome, and writes nothing. Why: the whole bar's main view is the Default Group, which the same rule governs.
    @Test("the whole bar's main view does not take a copy that holds a button pressing for its app")
    func theMainViewRefusesACopy() throws {
        let chrome = try chromeCopy()
        let run = try Run(ConfigDocument(groups: Fixtures.copyFirst(chrome), mainView: Fixtures.mediaKeys))
        let report = DefaultGroupWriter.setMainView(chrome.id, owner: run.owner)
        #expect(report.outcome == .refused(message: "Used only with Chrome"))
        #expect(run.files.writes == 0, "nothing is written")
        #expect(run.owner.document.mainView == Fixtures.mediaKeys, "the main view is as it was")
    }

    /// Input: holding fn is set to Chrome's copy. Expected: the writer refuses with the words that name Chrome, writes
    /// nothing, and holding fn stays as it was. Why: the holding-fn choice follows the same rule as the Default Group.
    @Test("holding fn does not show a copy that holds a button pressing for its app")
    func theHoldFnChoiceRefusesACopy() throws {
        let chrome = try chromeCopy()
        let run = try Run(ConfigDocument(groups: Fixtures.copyFirst(chrome)))
        let report = FnHoldWriter.choose(.group(chrome.id), owner: run.owner)
        #expect(report.outcome == .refused(message: "Used only with Chrome"))
        #expect(run.files.writes == 0, "nothing is written")
        #expect(run.owner.document.fnHold == ConfigDocument.defaultFnHold, "holding fn is as it was")
    }

    /// Input: a copy that holds only a button that presses from anywhere, set as the Default Group and as the holding
    /// fn choice. Expected: both writes are taken. Why: such a copy restricts nothing as a bar-wide choice.
    @Test(
        "a copy holding only buttons that press from anywhere is still chosen for the Default and holding fn")
    func aBareCopyIsChosenAsBefore() throws {
        let bare = Fixtures.chromeCopy([Fixtures.appCommand])
        let document = ConfigDocument(
            groups: Fixtures.copyFirst(bare), mainView: Fixtures.mediaKeys, appViewsTakeOver: false)
        let run = try Run(document)
        #expect(DefaultGroupWriter.choose(.group(bare.id), owner: run.owner).outcome == .written)
        #expect(FnHoldWriter.choose(.group(bare.id), owner: run.owner).outcome == .written)
    }
}
