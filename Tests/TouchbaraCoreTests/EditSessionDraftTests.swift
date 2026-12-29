import Testing

@testable import TouchbaraCore

@Suite("Edit session draft")
struct EditSessionDraftTests {
    @Test("a new session shows the chosen group and has no edits")
    func newSessionShowsLayer() throws {
        // Input: the defaults, with the media-keys group chosen on a 1200 point bar. Expected: the session shows that
        // group, its items are the prebuilt media keys, and the draft is clean. Why: a new session starts with no
        // edits.
        let session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.mediaKeys.id, width: 1200)
        #expect(session.layer == PrebuiltGroups.mediaKeys.id)
        #expect(session.items == PrebuiltGroups.mediaKeys.items)
        #expect(!session.isDirty)
    }

    @Test("a session for an id that is not a group is nil")
    func unknownGroupHasNoSession() {
        // Input: the defaults, and the group id "no-such-group", which the config does not have. Expected: no session.
        // Why: an edit session shows a group of the config, so an id that names no group has nothing to show.
        let unknown = GroupID("no-such-group")!
        #expect(EditSession(config: ConfigDocument.defaults, layer: unknown, barWidth: 1200) == nil)
    }

    @Test("showing a group id that is not in the config is refused, and the shown group does not change")
    func showingUnknownGroupIsRefused() throws {
        // Input: the function-key group is shown, and the session is asked to show "no-such-group". Expected: the show
        // is refused with unknownGroup, and the function-key group is still the shown one. Why: a show can only land
        // on a group of the config.
        var session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.show(GroupID("no-such-group")!) == .refused(.unknownGroup))
        #expect(session.layer == PrebuiltGroups.functionKeys.id)
    }

    @Test("removing an item makes the draft dirty")
    func removingMakesDirty() throws {
        // Input: a function-key group of two 100 point buttons at 400 points. Expected: removing "b" applies and the
        // draft is dirty. Why: an applied edit makes the draft differ from the config it started from.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 400)
        #expect(session.remove("b") == .applied)
        #expect(session.isDirty)
    }

    @Test("putting a removed item back where it was returns the draft to clean")
    func restoredDraftIsClean() throws {
        // Input: a function-key group of two 100 point buttons at 400 points; "a" is removed, then put back at index
        // 0. Expected: unused was "a" in between, and the draft is clean again. Why: an edit that is undone leaves
        // nothing to save.
        var session = try EditFixtures.session(
            EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()), width: 400)
        #expect(session.remove("a") == .applied)
        #expect(session.resultingConfig.unused.map(\.id) == ["a"])
        #expect(session.insert(EditFixtures.button("a"), at: 0) == .applied)
        #expect(!session.isDirty)
    }

    @Test("showing the other group or changing the bar width is not an edit")
    func viewChangesAreNotEdits() throws {
        // Input: the defaults, with the function-key group shown at 1200 points; the media-keys group is then shown
        // and the bar width is set to 900. Expected: both succeed, the shown group and the width change, and the draft
        // stays clean. Why: looking at another group or a narrower bar changes nothing a save would write.
        var session = try EditFixtures.session(
            ConfigDocument.defaults, layer: PrebuiltGroups.functionKeys.id, width: 1200)
        #expect(session.show(PrebuiltGroups.mediaKeys.id) == .applied)
        #expect(session.layer == PrebuiltGroups.mediaKeys.id)
        session.setBarWidth(900)
        #expect(session.barWidth == 900)
        #expect(!session.isDirty)
    }

    @Test("edits keep the bar height and the unused items of the config the session started from")
    func editsKeepBarHeightAndUnused() throws {
        // Input: a 52 point bar with a function-key group of two buttons and one unused item "kept"; "a" is removed.
        // Expected: the bar height stays 52, and unused holds "a" and "kept". Why: an edit changes only the groups and
        // the unused items it touches.
        let kept = EditFixtures.button("kept", title: "Kept")
        let config = EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(), unused: [kept], barHeight: 52)
        var session = try EditFixtures.session(config, width: 400)
        #expect(session.remove("a") == .applied)
        #expect(session.resultingConfig.barHeight == 52)
        #expect(session.resultingConfig.unused.map(\.id).sorted() == ["a", "kept"])
    }

    @Test("the session keeps the config it started from, whatever the edits")
    func keepsOriginalConfig() throws {
        // Input: a 52 point bar with a function-key group of two buttons; "a" is removed. Expected: the draft differs
        // from the config, and the session still holds the config it started from. Why: a save compares the draft with
        // that original.
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer(), barHeight: 52)
        var session = try EditFixtures.session(config, width: 400)
        #expect(session.remove("a") == .applied)
        #expect(session.resultingConfig != config)
        #expect(session.original == config)
    }
}
