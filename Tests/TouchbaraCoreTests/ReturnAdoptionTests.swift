import Testing

@testable import TouchbaraCore

/// The running config these tests adopt a return change into, and the id of the hand-made group that only that config
/// holds.
private struct Running {
    /// The document the bar runs with: the prebuilt groups and a hand-made group, a main view, a height and a take-over
    /// setting that the owner's document does not start with, and the return settings of 10 seconds and two clicks.
    let document: ConfigDocument
    /// The id of the hand-made group, a group no prebuilt group is and the owner's document does not hold.
    let handmade: GroupID
}

/// The running config as the bar runs with it at the start of a run.
private func runningDocument() throws -> Running {
    let handmade = try #require(GroupID("handmade"), "'handmade' is not a group id")
    var document = ConfigDocument(
        barHeight: 50, groups: PrebuiltGroups.all, mainView: PrebuiltGroups.mediaKeys.id,
        appViewsTakeOver: false, returnSeconds: 10, returnClicks: .two)
    document.groups.append(
        BarGroup(id: handmade, name: "Hand Made", symbol: "wrench", items: [EditFixtures.button("notes")]))
    return Running(document: document, handmade: handmade)
}

/// The running config with the return settings of `policy` put on it, and nothing else changed.
private func expectedDocument(_ running: ConfigDocument, after policy: ReturnPolicy) -> ConfigDocument {
    var expected = running
    expected.returnSeconds = policy.seconds
    expected.returnClicks = policy.clicks
    return expected
}

/// The return settings of the running config change by one answer of the owner, and by no other. The bar and the menu
/// run with the running config, so a change that reached the run (`.written` or `.heldInMemory`) sets the seconds and
/// the clicks, and `.unchanged` or `.refused` leave the running config exactly as it was. No other field of the run
/// moves, as with the take-over setting.
@Suite("Adopting the return settings into the running config")
struct ReturnAdoptionTests {
    /// Input: the running config (10 seconds, two clicks), the policy of 30 seconds with the timer only, and the
    /// outcome `.written`. Expected: the running config with only `returnSeconds` 30 and `returnClicks` timer changed.
    /// Why: the requested values differ from the running ones, so a toggle of either setting cannot pass, and every
    /// other field of the run stays as the run had it.
    @Test("a written change sets the seconds and the clicks and nothing else moves")
    func aWrittenChangeSetsTheSecondsAndTheClicks() throws {
        let running = try runningDocument()
        let policy = ReturnPolicy(seconds: 30, clicks: .timer)
        let adopted = ReturnAdoption.running(running.document, policy: policy, outcome: .written)
        #expect(adopted == expectedDocument(running.document, after: policy), "only the two settings change")
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
    }

    /// Input: the running config, the policy of 30 seconds with the timer only, and the outcome
    /// `.heldInMemory(.fileChanged)`. Expected: the running config with only the two settings changed. Why: a change
    /// the file could not take is still the run's change, so the bar follows it for this run, and nothing else moves.
    @Test("a change held in memory sets the seconds and the clicks and nothing else moves")
    func aHeldChangeSetsTheSecondsAndTheClicks() throws {
        let running = try runningDocument()
        let policy = ReturnPolicy(seconds: 30, clicks: .timer)
        let adopted = ReturnAdoption.running(
            running.document, policy: policy, outcome: .heldInMemory(.fileChanged))
        #expect(adopted == expectedDocument(running.document, after: policy), "only the two settings change")
    }

    /// Input: the running config and the policy of 30 seconds with the timer only, held in memory for each of the six
    /// reasons of `ConfigHoldReason`. Expected: the run takes the seconds and the clicks of the policy for every
    /// reason. Why: a held change is the run's change whatever the reason, so the rule does not depend on why the file
    /// was left alone.
    @Test("every held reason sets the return settings of the run")
    func everyHeldReasonSetsTheReturnSettings() throws {
        let running = try runningDocument()
        let policy = ReturnPolicy(seconds: 30, clicks: .timer)
        let reasons: [ConfigHoldReason] = [
            .blocked(message: "The file is locked."),
            .fileUnusable(message: "The shape is wrong."),
            .fileHasWarnings,
            .fileChanged,
            .unreadable(message: "No permission."),
            .writeFailed(message: "No space left.")
        ]
        for reason in reasons {
            let adopted = ReturnAdoption.running(
                running.document, policy: policy, outcome: .heldInMemory(reason))
            #expect(
                adopted == expectedDocument(running.document, after: policy), Comment(rawValue: "\(reason)"))
        }
    }

    /// Input: the running config (10 seconds, two clicks) and the policy of exactly those values, with the outcome
    /// `.written`. Expected: the running config exactly as it was. Why: a request equal to the run's own settings
    /// leaves them as they are, so a toggle of either setting cannot pass.
    @Test("a written change equal to the running settings leaves them as they are")
    func aWrittenChangeEqualToTheRunningSettingsLeavesThemAsTheyAre() throws {
        let running = try runningDocument()
        let adopted = ReturnAdoption.running(
            running.document, policy: ReturnPolicy(seconds: 10, clicks: .two), outcome: .written)
        #expect(adopted == running.document, "the two settings are the ones the run already had")
    }

    /// Input: the running config and the policy of 5 seconds with one click, with the outcome `.unchanged`, which the
    /// owner gives when the file already holds those values. Expected: the running config exactly as it was. Why: an
    /// unchanged request is no change the owner took, so no field of the run may move, the two settings least of all.
    @Test("an unchanged change leaves the running config exactly as it was")
    func anUnchangedChangeLeavesTheRunningConfigAsItWas() throws {
        let running = try runningDocument()
        let adopted = ReturnAdoption.running(
            running.document, policy: ReturnPolicy(seconds: 5, clicks: .one), outcome: .unchanged)
        #expect(adopted == running.document, "nothing of the running config changes")
    }

    /// Input: the running config, the policy of 30 seconds with the timer only, and the outcome `.refused` with its
    /// message. Expected: the running config exactly as it was. Why: a refused change was dropped, so the run goes on
    /// with the settings it had, and no field of it may move.
    @Test("a refused change leaves the running config exactly as it was")
    func aRefusedChangeLeavesTheRunningConfigAsItWas() throws {
        let running = try runningDocument()
        let adopted = ReturnAdoption.running(
            running.document, policy: ReturnPolicy(seconds: 30, clicks: .timer),
            outcome: .refused(message: "The change would break a rule."))
        #expect(adopted == running.document, "nothing of the running config changes")
    }

    /// Input: a clean file that holds the defaults (5 seconds, one click), the owner started on it, and the change to
    /// 30 seconds with the timer only, which the owner writes. Expected: the outcome is `.written`, and the running
    /// config has only the two settings of that change. Why: the adoption takes the owner's answer, and the run keeps
    /// the content only it holds (the hand-made group), so the run is not a copy of the owner's document.
    @Test("a return change the owner wrote is adopted and the hand-made group stays")
    func aReturnChangeTheOwnerWroteIsAdopted() throws {
        let running = try runningDocument()
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let policy = ReturnPolicy(seconds: 30, clicks: .timer)
        let outcome = owner.update {
            $0.returnSeconds = policy.seconds
            $0.returnClicks = policy.clicks
        }
        #expect(outcome == .written, "the owner writes the change")
        let adopted = ReturnAdoption.running(running.document, policy: policy, outcome: outcome)
        #expect(adopted == expectedDocument(running.document, after: policy), "only the two settings change")
        #expect(adopted.groups.contains { $0.id == running.handmade }, "the hand-made group is still there")
    }

    /// Input: a clean file that holds the defaults, the owner started on it, and the change to 10 seconds with two
    /// clicks, which equal the run's settings and differ from the owner's, so the owner writes it. Expected: the
    /// outcome is `.written`, and the running config is exactly as it was. Why: a change equal to the run's own
    /// settings leaves them as they are even when the owner's document holds other values, so a copy of the owner's
    /// values cannot pass.
    @Test("a return change the owner wrote that equals the run's settings leaves the run as it was")
    func aReturnChangeEqualToTheRunsSettingsLeavesTheRunAsItWas() throws {
        let running = try runningDocument()
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let policy = ReturnPolicy(seconds: 10, clicks: .two)
        let outcome = owner.update {
            $0.returnSeconds = policy.seconds
            $0.returnClicks = policy.clicks
        }
        #expect(outcome == .written, "the owner writes the change")
        let adopted = ReturnAdoption.running(running.document, policy: policy, outcome: outcome)
        #expect(adopted == running.document, "the run keeps its own settings and its own content")
    }

    /// Input: a clean file the owner started on, another hand then writes other valid bytes over it, and the owner's
    /// change to 30 seconds with the timer only, which is held as `.heldInMemory(.fileChanged)`. Expected: the running
    /// config has only the two settings of that change. Why: a change held in memory is the run's change, so the bar
    /// follows the settings for this run, while the file keeps the other hand's values.
    @Test("a return change held because another hand changed the file is adopted for the run")
    func aHeldReturnChangeIsAdoptedForTheRun() throws {
        let running = try runningDocument()
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let foreign = try OwnerFixtures.cleanFile(OwnerFixtures.otherDocument)
        let files = FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes])
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        files.files[OwnerFixtures.fileURL] = foreign
        let policy = ReturnPolicy(seconds: 30, clicks: .timer)
        let outcome = owner.update {
            $0.returnSeconds = policy.seconds
            $0.returnClicks = policy.clicks
        }
        #expect(outcome == .heldInMemory(.fileChanged), "a file another hand changed is never written over")
        let adopted = ReturnAdoption.running(running.document, policy: policy, outcome: outcome)
        #expect(adopted == expectedDocument(running.document, after: policy), "only the two settings change")
    }

    /// Input: a clean file the owner started on, and the change to 3 seconds, a value the file does not allow.
    /// Expected: the owner refuses it without writing, and the running config exactly as it was. Why: a refused change
    /// reaches the run as no change, so a value the file would warn on never reaches the bar.
    @Test("a return seconds the file does not allow is refused and the run keeps its settings")
    func aRefusedReturnChangeLeavesTheRunAsItWas() throws {
        let running = try runningDocument()
        let bytes = try OwnerFixtures.cleanFile(OwnerFixtures.baseDocument)
        let files = RecordingFiles(files: FakeConfigFiles(files: [OwnerFixtures.fileURL: bytes]))
        let owner = OwnerFixtures.owner(on: bytes, access: files)
        let outcome = owner.update { $0.returnSeconds = 3 }
        guard case .refused = outcome else {
            Issue.record("a seconds value of 3 should be refused by the owner, got \(outcome)")
            return
        }
        let adopted = ReturnAdoption.running(
            running.document, policy: ReturnPolicy(seconds: 3, clicks: .two), outcome: outcome)
        #expect(adopted == running.document, "nothing of the running config changes")
        #expect(files.writes == 0, "the refused change never reaches the file")
    }
}
