import Foundation
import Testing

@testable import TouchbaraCore

/// The group id of the prebuilt media-keys group, the group these tests pin.
private let mediaKeys = PrebuiltGroups.mediaKeys.id

/// The group id of the prebuilt function-keys group, the group a running config already holds a pin of.
private let functionKeys = PrebuiltGroups.functionKeys.id

/// The bundle id of the app the per-app pins are made for.
private let appKey = "com.example.app"

/// The bundle id of another app, which already has its own view and whose entry a pin must leave alone.
private let otherAppKey = "com.example.other"

/// The running config of these tests: the document the bar runs with, and the id of the hand-made group it holds, which is
/// the group a hand added to config.json after launch and Edit Bar picked up.
private struct Running {
    /// The document the bar runs with: the two prebuilt groups, the hand-made group, an entry for `otherAppKey` in
    /// `appMainViews`, `returnSeconds` 10 and `returnClicks` two.
    let document: ConfigDocument
    /// The id of the hand-made group, a group no config file has and no prebuilt group is.
    let handmade: GroupID
}

/// The running config these tests adopt a pin into, and the group only that config has.
///
/// Every field named here is one the owner's document does not hold, so a pin that replaced the running config with the
/// owner's document would drop the hand-made group and the settings of the run.
private func runningDocument() throws -> Running {
    let handmade = try #require(GroupID("handmade"), "'handmade' is not a group id")
    var document = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items)
    document.groups.append(
        BarGroup(id: handmade, name: "Hand Made", symbol: "wrench", items: [EditFixtures.button("notes")]))
    document.appMainViews[otherAppKey] = functionKeys.rawValue
    document.returnSeconds = 10
    document.returnClicks = .two
    return Running(document: document, handmade: handmade)
}

/// A pin press changes the running config by the pin alone: the operation the owner reported for one app's entry, and
/// nothing else, and only when the owner took the pin. The running config holds what the owner's document does not, such
/// as a group a hand added to config.json after launch and Edit Bar picked up, so a pin that replaced the running config
/// with the owner's document would drop that content. A whole-bar main view is `DefaultGroupAdoptionTests`.
@Suite("Adopting a pin of one app into the running config")
struct PinAdoptionTests {
    /// Input: the running config, which already holds an entry for `otherAppKey`, and a pin of media keys for `appKey`
    /// that is held in memory, reported as the save of media keys. Expected: only `appMainViews["com.example.app"]` is set
    /// to the raw value of the group, `mainView` is still nil, the other app's entry stays and every other field is as it
    /// was. Why: a pin of one app names that app alone, so the bar's own main view is left alone.
    @Test("a pin held for one app sets only that app's entry")
    func aPinHeldForOneAppSetsOnlyThatAppsEntry() throws {
        let running = try runningDocument()
        let pinned = PinAdoption.running(
            running.document, appKey: appKey, operation: .save(mediaKeys),
            outcome: .heldInMemory(.fileChanged))
        var expected = running.document
        expected.appMainViews[appKey] = mediaKeys.rawValue
        #expect(pinned == expected, "the app pin is the only change of the running config")
        #expect(pinned.mainView == nil, "the main view of the bar is untouched")
        #expect(pinned.appMainViews[otherAppKey] == functionKeys.rawValue, "the other app keeps its view")
    }

    /// Input: the running config and a pin of media keys for `appKey` that reached the file, reported as the save. Expected:
    /// only `appMainViews["com.example.app"]` is set to the raw value of the group, `mainView` is still nil and the other
    /// app's entry stays. Why: the file the owner wrote is not the running config, so the run keeps its own groups and
    /// settings and takes the pin of that app alone.
    @Test("a written pin for one app sets only that app's entry")
    func aWrittenPinForOneAppSetsOnlyThatAppsEntry() throws {
        let running = try runningDocument()
        let pinned = PinAdoption.running(
            running.document, appKey: appKey, operation: .save(mediaKeys), outcome: .written)
        var expected = running.document
        expected.appMainViews[appKey] = mediaKeys.rawValue
        #expect(pinned == expected, "the app pin is the only change of the running config")
        #expect(pinned.mainView == nil, "the main view of the bar is untouched")
        #expect(pinned.appMainViews[otherAppKey] == functionKeys.rawValue, "the other app keeps its view")
    }

    /// Input: the running config, which holds an entry of media keys for `appKey`, and the delete the owner reported for
    /// that app, held in memory. Expected: the entry of `appKey` is gone, the other app's entry stays and every other field
    /// is as it was. Why: a delete the file could not take is still the run's change, and it names that app alone.
    @Test("a delete held in memory removes only that app's entry")
    func aDeleteHeldInMemoryRemovesOnlyThatAppsEntry() throws {
        let running = try runningDocument()
        var before = running.document
        before.appMainViews[appKey] = mediaKeys.rawValue
        let adopted = PinAdoption.running(
            before, appKey: appKey, operation: .delete, outcome: .heldInMemory(.fileHasWarnings))
        var expected = before
        expected.appMainViews[appKey] = nil
        #expect(adopted == expected, "the delete is the only change of the running config")
        #expect(adopted.appMainViews[otherAppKey] == functionKeys.rawValue, "the other app keeps its view")
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
    }

    /// Input: the owner of a clean file whose entry for `appKey` is media keys and whose first group is function keys, and a
    /// pin of function keys for `appKey`, which is the normal view of that app, so the owner reports the delete and writes
    /// it. The running config holds media keys as its main view, so a save decided again on it would differ. Expected: the
    /// owner's report is the delete, and the adopted config has no entry for `appKey`. Why: the reported delete is applied
    /// to the run, and the run's own main view does not turn it into a save.
    @Test("the reported delete is applied to a running config whose main view differs")
    func theReportedDeleteIsAppliedToADifferingRunningConfig() throws {
        var owned = OwnerFixtures.baseDocument
        owned.appMainViews[appKey] = mediaKeys.rawValue
        let bytes = try OwnerFixtures.cleanFile(owned)
        let files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let report = PinWriter.pin(functionKeys, appKey: appKey, owner: owner)
        #expect(report.operation == .delete, "the owner decides the first group is this app's normal view")
        #expect(report.outcome == .written)
        var running = try runningDocument().document
        running.mainView = mediaKeys
        running.appMainViews[appKey] = mediaKeys.rawValue
        let adopted = PinAdoption.running(
            running, appKey: appKey, operation: report.operation, outcome: report.outcome)
        #expect(adopted.appMainViews[appKey] == nil, "the reported delete removes the entry")
        #expect(adopted.mainView == mediaKeys, "the run's own main view is untouched")
        #expect(adopted.appMainViews[otherAppKey] == functionKeys.rawValue, "the other app keeps its view")
    }

    /// Input: a running config whose main view is media keys and whose entry for `appKey` is media keys, and the
    /// reported delete for that app, which the owner held in memory. Expected: the adopted config has no entry for
    /// `appKey` and its main view is still media keys. Why: a held delete is applied to the run as a written one is,
    /// and the reported operation is applied as it is, not decided again on the run's own main view.
    @Test("a delete held in memory is applied to a running config whose main view differs")
    func aHeldDeleteIsAppliedToADifferingRunningConfig() throws {
        var running = try runningDocument().document
        running.mainView = mediaKeys
        running.appMainViews[appKey] = mediaKeys.rawValue
        let adopted = PinAdoption.running(
            running, appKey: appKey, operation: .delete, outcome: .heldInMemory(.fileChanged))
        #expect(adopted.appMainViews[appKey] == nil, "the held delete removes the entry")
        #expect(adopted.mainView == mediaKeys, "the run's own main view is untouched")
    }

    /// Input: the running config with media keys saved for `appKey`, and a delete the owner refused, with its message.
    /// Expected: the running config exactly as it was, the entry still there. Why: a refused delete is no change the owner
    /// took, so the entry and the row that shows it stay.
    @Test("a refused delete leaves the entry in the running config")
    func aRefusedDeleteLeavesTheEntry() throws {
        let running = try runningDocument()
        var before = running.document
        before.appMainViews[appKey] = mediaKeys.rawValue
        let adopted = PinAdoption.running(
            before, appKey: appKey, operation: .delete, outcome: .refused(message: "no such group"))
        #expect(adopted == before, "nothing of the running config changes")
        #expect(adopted.appMainViews[appKey] == mediaKeys.rawValue, "the entry is still there")
    }
}
