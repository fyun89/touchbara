import Foundation
import Testing

@testable import TouchbaraCore

/// The group id of the prebuilt function-keys group, the group the running config holds before a change.
private let functionKeys = PrebuiltGroups.functionKeys.id

/// The group id of the prebuilt media-keys group, the group a change sets as the main view.
private let mediaKeys = PrebuiltGroups.mediaKeys.id

/// The bundle id of another app, which already has its own choice and whose entry no change may move.
private let otherAppKey = "com.example.other"

/// The running config of these tests: the document the bar runs with, and the id of the hand-made group only that config
/// holds, which a hand added to config.json after launch and Edit Bar picked up.
private struct Running {
    /// The document the bar runs with: the prebuilt groups, the hand-made group, an entry for `otherAppKey`,
    /// `returnSeconds` 10 and `returnClicks` two, with take-over as given.
    var document: ConfigDocument
    /// The id of the hand-made group, a group no config file has and no prebuilt group is.
    let handmade: GroupID
}

/// The running config these tests adopt a change into, with take-over `takeOver`.
private func runningDocument(takeOver: Bool = true) throws -> Running {
    let handmade = try #require(GroupID("handmade"), "'handmade' is not a group id")
    var document = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items)
    document.groups.append(
        BarGroup(id: handmade, name: "Hand Made", symbol: "wrench", items: [EditFixtures.button("notes")]))
    document.appMainViews[otherAppKey] = functionKeys.rawValue
    document.appViewsTakeOver = takeOver
    document.returnSeconds = 10
    document.returnClicks = .two
    return Running(document: document, handmade: handmade)
}

/// The Default Group change of the running config. A Default Group change the owner took (`.written` or `.heldInMemory`)
/// is applied to the run as the operation the owner reported, and nothing else of the run moves. A change the owner did
/// not take (`.unchanged` or `.refused`) leaves the run exactly as it was, so the rule does not depend on why the file was
/// left alone. This replaces the take-over adoption and the whole-bar pin adoption, with the same answers.
@Suite("Adopting a Default Group change into the running config")
struct DefaultGroupAdoptionTests {
    /// Input: a running config with take-over on, and the reported change that sets media keys, keeps function keys as the
    /// Secondary Group and turns take-over off, with the outcome `.written`. Expected: the running config with only those
    /// three fields changed, the hand-made group still in it and the return settings unchanged. Why: a change that reached
    /// the file is one the run takes, and it says nothing about the content the run holds beyond the owner's document.
    @Test("a written change turns the take-over off and nothing else moves")
    func aWrittenChangeTurnsTheTakeOverOff() throws {
        let running = try runningDocument(takeOver: true)
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: .chooseGroup(mediaKeys, secondary: functionKeys), outcome: .written)
        var expected = running.document
        expected.mainView = mediaKeys
        expected.secondaryGroup = functionKeys
        expected.appViewsTakeOver = false
        #expect(adopted == expected, "the three fields are the only change of the running config")
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
        #expect(adopted.returnSeconds == 10, "the return seconds of the run stay")
        #expect(adopted.returnClicks == .two, "and so do its return clicks")
    }

    /// Input: a running config with take-over off and no Secondary Group, and the reported change that restores App Group
    /// with function keys as the Secondary Group, with the outcome `.written`. Expected: take-over on, the main view function
    /// keys, no stored Secondary Group, and nothing else moved. Why: the other direction of the same rule, so App Group is
    /// not only ever left.
    @Test("a written change turns the take-over on and removes the stored Secondary Group")
    func aWrittenChangeTurnsTheTakeOverOn() throws {
        var running = try runningDocument(takeOver: false)
        running.document.secondaryGroup = mediaKeys
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: .chooseAppGroup(secondary: functionKeys), outcome: .written)
        var expected = running.document
        expected.mainView = functionKeys
        expected.secondaryGroup = nil
        expected.appViewsTakeOver = true
        #expect(adopted == expected, "the change is the only change of the running config")
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
    }

    /// Input: a running config with take-over on, and the reported change that turns it off, with the outcome
    /// `.heldInMemory(.fileChanged)`. Expected: the same running config as a written change. Why: a change the file could
    /// not take is still the run's change, so the bar follows it for this run, and nothing else moves.
    @Test("a change held in memory turns the take-over off and nothing else moves")
    func aHeldChangeTurnsTheTakeOverOff() throws {
        let running = try runningDocument(takeOver: true)
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: .chooseGroup(mediaKeys, secondary: functionKeys),
            outcome: .heldInMemory(.fileChanged))
        var expected = running.document
        expected.mainView = mediaKeys
        expected.secondaryGroup = functionKeys
        expected.appViewsTakeOver = false
        #expect(adopted == expected, "the change is the only change of the running config")
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
    }

    /// Input: a running config with take-over on, and the reported change that turns it off, held in memory for each of the
    /// six reasons of `ConfigHoldReason`. Expected: the run has take-over off and media keys as its main view for every
    /// reason. Why: a held change is the run's change whatever the reason, so the rule does not depend on why the file was
    /// left alone.
    @Test("every held reason applies the change to the run")
    func everyHeldReasonAppliesTheChange() throws {
        let running = try runningDocument(takeOver: true)
        let reasons: [ConfigHoldReason] = [
            .blocked(message: "The file is locked."),
            .fileUnusable(message: "The shape is wrong."),
            .fileHasWarnings,
            .fileChanged,
            .unreadable(message: "No permission."),
            .writeFailed(message: "No space left.")
        ]
        for reason in reasons {
            let adopted = DefaultGroupAdoption.running(
                running.document, operation: .chooseGroup(mediaKeys, secondary: functionKeys),
                outcome: .heldInMemory(reason))
            #expect(adopted.appViewsTakeOver == false, Comment(rawValue: "\(reason)"))
            #expect(adopted.mainView == mediaKeys, Comment(rawValue: "\(reason)"))
        }
    }

    /// Input: a running config with take-over on, the reported change, and the outcome `.unchanged`. Expected: the running
    /// config exactly as it was. Why: an unchanged change is no change the owner took, so no field of the run may move.
    @Test("an unchanged change leaves the running config exactly as it was")
    func anUnchangedChangeLeavesTheRunningConfigExactlyAsItWas() throws {
        let running = try runningDocument(takeOver: true)
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: .chooseGroup(mediaKeys, secondary: functionKeys), outcome: .unchanged
        )
        #expect(adopted == running.document, "nothing of the running config changes")
    }

    /// Input: a running config with take-over on, the reported change, and the outcome `.refused` with its message.
    /// Expected: the running config exactly as it was. Why: a refused change was dropped, so the run goes on with what it
    /// already had, and no field of it may move.
    @Test("a refused change leaves the running config exactly as it was")
    func aRefusedChangeLeavesTheRunningConfigExactlyAsItWas() throws {
        let running = try runningDocument(takeOver: true)
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: .chooseAppGroup(secondary: functionKeys),
            outcome: .refused(message: "The change would break a rule."))
        #expect(adopted == running.document, "nothing of the running config changes")
    }

    /// Input: the owner of a clean file with take-over on, and a Default Group change the owner makes through
    /// `DefaultGroupWriter`, which the file takes, so the outcome is `.written`. Expected: the running config holds the
    /// change the owner wrote, the hand-made group is still in it and the return settings of the run are unchanged. Why:
    /// the app adopts the owner's own write into the running config, and the run keeps the content the owner does not hold.
    @Test("a change the owner wrote is adopted and the hand-made group stays")
    func aChangeTheOwnerWroteIsAdopted() throws {
        let running = try runningDocument(takeOver: true)
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let report = DefaultGroupWriter.choose(.group(mediaKeys), owner: owner)
        #expect(report.outcome == .written)
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: report.operation, outcome: report.outcome)
        #expect(adopted.appViewsTakeOver == false, "the take-over of the run is the one the owner wrote")
        #expect(adopted.mainView == mediaKeys)
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
        #expect(adopted.returnSeconds == 10, "the settings of the run stay theirs")
        #expect(adopted.returnClicks == .two, "the run keeps its own clicks too")
    }

    /// Input: a running config with take-over on and media keys as the Default Group the run has not yet shown, and the
    /// reported whole-bar main view of media keys, held in memory. Expected: the running config with only `mainView` set to
    /// media keys, the hand-made group still in it and the return seconds and clicks still set. Why: a main view the file
    /// could not take is still taken by the app, and nothing else may move.
    @Test("a whole-bar main view held in memory sets the main view and nothing else")
    func aWholeBarViewHeldInMemorySetsTheMainViewAndNothingElse() throws {
        let running = try runningDocument(takeOver: true)
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: .setMainView(mediaKeys), outcome: .heldInMemory(.fileChanged))
        var expected = running.document
        expected.mainView = mediaKeys
        #expect(adopted == expected, "the main view is the only change of the running config")
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
        #expect(adopted.returnSeconds == 10, "the return seconds of the run stay")
        #expect(adopted.returnClicks == .two, "and so do its return clicks")
    }

    /// Input: the running config and the whole-bar main view of media keys that reached the file. Expected: the running
    /// config with only `mainView` set to media keys, and the hand-made group still in it. Why: a main view that reached the
    /// file is the view the bar set, and it says nothing about the content the running config holds beyond the owner's
    /// document.
    @Test("a written whole-bar main view sets the main view and nothing else")
    func aWrittenWholeBarViewSetsTheMainViewAndNothingElse() throws {
        let running = try runningDocument(takeOver: true)
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: .setMainView(mediaKeys), outcome: .written)
        var expected = running.document
        expected.mainView = mediaKeys
        #expect(adopted == expected, "the main view is the only change of the running config")
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
    }

    /// Input: the running config with take-over on, and a whole-bar main view the owner refused, with its message.
    /// Expected: the running config exactly as it was, with the hand-made group still in it. Why: a refusal is no change
    /// of the config at all, so no field of the run may move.
    @Test("a refused whole-bar main view leaves the running config exactly as it was")
    func aRefusedWholeBarViewLeavesTheRunningConfigAsItWas() throws {
        let running = try runningDocument(takeOver: true)
        var before = running.document
        before.mainView = functionKeys
        let adopted = DefaultGroupAdoption.running(
            before, operation: .setMainView(mediaKeys), outcome: .refused(message: "no such group"))
        #expect(adopted == before, "nothing of the running config changes")
        #expect(adopted.mainView == functionKeys, "the main view is still the one it was")
    }

    /// Input: a running config whose main view is function keys, and a whole-bar main view of media keys whose outcome is
    /// `.unchanged`. Expected: the running config exactly as it was. Why: only a change the owner took changes the running
    /// config, and an unchanged one is no change the owner took.
    @Test("an unchanged whole-bar main view leaves the running config exactly as it was")
    func anUnchangedWholeBarViewLeavesTheRunningConfigAsItWas() throws {
        let running = try runningDocument(takeOver: true)
        var before = running.document
        before.mainView = functionKeys
        let adopted = DefaultGroupAdoption.running(
            before, operation: .setMainView(mediaKeys), outcome: .unchanged)
        #expect(adopted == before, "nothing of the running config changes")
        #expect(adopted.mainView == functionKeys, "the main view is still the one it was")
    }

    /// Input: the owner of a clean file, a running config with the hand-made group the owner has no group for, and one
    /// whole-bar main view of media keys, which the owner has; then a pin of the hand-made group, which the owner refuses.
    /// Expected: the first change leaves the adopted config with media keys as its main view and the hand-made group, and
    /// the refused one leaves that config as it was. Why: a whole-bar main view used to replace the running config with the
    /// owner's document and drop the group a hand added to config.json after launch.
    @Test("a whole-bar main view keeps the group of the running config the owner does not have")
    func aWholeBarViewKeepsTheGroupOfTheRunningConfigTheOwnerDoesNotHave() throws {
        let running = try runningDocument(takeOver: true)
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let written = DefaultGroupWriter.setMainView(mediaKeys, owner: owner)
        #expect(written.outcome == .written)
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: written.operation, outcome: written.outcome)
        #expect(adopted.mainView == mediaKeys, "the main view is the one the owner wrote")
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
        #expect(adopted.returnSeconds == 10, "the settings of the run stay theirs")
        #expect(adopted.returnClicks == .two, "the run keeps its own clicks too")
        let refused = DefaultGroupWriter.setMainView(running.handmade, owner: owner)
        guard case .refused(let message) = refused.outcome else {
            Issue.record(
                "expected the main view of the hand-made group to be refused, got \(refused.outcome)")
            return
        }
        #expect(message.contains(running.handmade.rawValue), "the message names the group it refuses")
        let left = DefaultGroupAdoption.running(
            adopted, operation: refused.operation, outcome: refused.outcome)
        #expect(left == adopted, "a refused main view changes nothing of the running config")
    }

    /// Input: the differing running config of the test below, and the reported change held in memory. Expected: the
    /// running config takes the reported change as a written one does. Why: a held change reaches the run in the same
    /// way, so the bar shows the change while the file does not hold it yet.
    @Test("a change held in memory is applied to a running config that differs")
    func aHeldChangeIsAppliedToADifferingRunningConfig() throws {
        var running = try runningDocument(takeOver: false)
        running.document.mainView = mediaKeys
        running.document.secondaryGroup = functionKeys
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: .chooseGroup(functionKeys, secondary: mediaKeys),
            outcome: .heldInMemory(.fileHasWarnings))
        #expect(adopted.mainView == functionKeys)
        #expect(adopted.secondaryGroup == mediaKeys, "the Secondary Group the writer reported")
        #expect(adopted.appViewsTakeOver == false)
    }

    /// Input: a running config with take-over off and its own Secondary Group, function keys, and a change the owner reported
    /// on its own document, where take-over was on and media keys was the Secondary Group: the operation makes function
    /// keys the Default Group with media keys kept as the Secondary Group. Expected: the run takes the Secondary Group the
    /// operation names, media keys, and not the one the run held. Why: the reported operation is applied as the owner decided
    /// it, not decided again on the running config, so the two cannot disagree about the file.
    @Test("the reported operation is applied, not decided again on a running config that differs")
    func theReportedOperationIsAppliedToADifferingRunningConfig() throws {
        var running = try runningDocument(takeOver: false)
        running.document.mainView = mediaKeys
        running.document.secondaryGroup = functionKeys
        let adopted = DefaultGroupAdoption.running(
            running.document, operation: .chooseGroup(functionKeys, secondary: mediaKeys), outcome: .written)
        #expect(adopted.mainView == functionKeys)
        #expect(
            adopted.secondaryGroup == mediaKeys, "the Secondary Group the owner reported, not the run's own")
        #expect(adopted.appViewsTakeOver == false)
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
    }
}
