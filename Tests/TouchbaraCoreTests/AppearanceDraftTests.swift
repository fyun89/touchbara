import Testing

@testable import TouchbaraCore

/// The draft the Appearance tab edits: the bar changes only on Apply, so a fresh draft is clean and every
/// edit changes the draft alone until Apply or Revert.
@Suite("Appearance draft")
struct AppearanceDraftTests {
    /// A grey classic colour, `#E0E0E0`, which is not the default black.
    static let grey = HexColor(red: 224, green: 224, blue: 224)
    /// A blue glass tint, so the tint field holds a colour and not nil.
    static let blue = HexColor(red: 0, green: 0, blue: 255)
    /// Black, a classic colour to switch to and back again.
    static let black = HexColor(red: 0, green: 0, blue: 0)

    /// The look of the bar in these tests: a grey classic bar at 85 percent, untinted, with labels on. It is
    /// not `Appearance.defaults`, so an edit of any field is a change.
    static let greyBar = Appearance(
        style: .classic, classicColor: HexColor(red: 224, green: 224, blue: 224), classicOpacity: 0.85,
        glassTint: nil, labels: true
    )

    /// The same grey bar with a blue tint, at 75 percent and with the labels off: both style branches hold a
    /// value.
    static let tintedBar = Appearance(
        style: .classic, classicColor: HexColor(red: 224, green: 224, blue: 224), classicOpacity: 0.75,
        glassTint: HexColor(red: 0, green: 0, blue: 255), labels: false
    )

    /// Input: a new draft of the grey bar. Expected: `current` equals `applied`, `isDirty` is false, Apply and
    /// Revert are both disabled and `valueToApply()` is nil. Why: nothing was edited, so there is nothing to
    /// write and nothing to undo.
    @Test("a new draft is clean and offers no Apply or Revert")
    func newDraftIsClean() {
        let draft = AppearanceDraft(applied: Self.greyBar)
        #expect(draft.current == Self.greyBar)
        #expect(draft.applied == Self.greyBar)
        #expect(draft.isDirty == false)
        #expect(draft.canApply == false)
        #expect(draft.canRevert == false)
        #expect(draft.valueToApply() == nil)
    }

    /// Input: the style set to glass on a new draft. Expected: a dirty draft with Apply and Revert enabled.
    /// Why: a draft whose look differs from the bar is a pending change, and both buttons act on it.
    @Test("a style change makes the draft dirty")
    func styleChangeIsDirty() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setStyle(.glass)
        #expect(draft.isDirty)
        #expect(draft.canApply)
        #expect(draft.canRevert)
    }

    /// Input: the classic colour set to black on a new draft. Expected: a dirty draft with both buttons
    /// enabled. Why: the colour of the bar is what the user changes, so the draft holds it until Apply.
    @Test("a classic colour change makes the draft dirty")
    func classicColourChangeIsDirty() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setClassicColor(Self.black)
        #expect(draft.isDirty)
        #expect(draft.canApply)
        #expect(draft.canRevert)
    }

    /// Input: the opacity set to 0.5 on a new draft. Expected: a dirty draft with both buttons enabled. Why:
    /// the opacity is a change of the bar, so it is a pending change like any other.
    @Test("an opacity change makes the draft dirty")
    func opacityChangeIsDirty() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setClassicOpacity(0.5)
        #expect(draft.isDirty)
        #expect(draft.canApply)
        #expect(draft.canRevert)
    }

    /// Input: a glass tint set on a new draft. Expected: a dirty draft with both buttons enabled. Why: the
    /// tint is part of the look of the glass, so setting it is a change of the bar.
    @Test("a glass tint change makes the draft dirty")
    func glassTintChangeIsDirty() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setGlassTint(Self.blue)
        #expect(draft.isDirty)
        #expect(draft.canApply)
        #expect(draft.canRevert)
    }

    /// Input: the labels set off on a new draft. Expected: a dirty draft with both buttons enabled. Why: the
    /// labels are part of the look, so turning them off is a change of the bar.
    @Test("a labels change makes the draft dirty")
    func labelsChangeIsDirty() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setLabels(false)
        #expect(draft.isDirty)
        #expect(draft.canApply)
        #expect(draft.canRevert)
    }

    /// Input: the colour set to black and then back to grey, and the labels set off and then back on. Expected:
    /// a clean draft again, with Apply and Revert disabled. Why: a change undone by hand is no change, and the
    /// buttons follow the draft and not the history of the edits.
    @Test("a change undone by hand leaves a clean draft")
    func changeUndoneByHandCleansTheDraft() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setClassicColor(Self.black)
        #expect(draft.isDirty)
        draft.setClassicColor(Self.greyBar.classicColor)
        #expect(draft.isDirty == false)
        #expect(draft.canApply == false)
        #expect(draft.canRevert == false)
        draft.setLabels(false)
        #expect(draft.isDirty)
        draft.setLabels(true)
        #expect(draft.isDirty == false)
        #expect(draft.current == Self.greyBar)
        #expect(draft.valueToApply() == nil)
    }

    /// Input: an opacity of 0.83, which is not on a step. Expected: 0.85 stored, with every other field of the
    /// draft kept. Why: the slider offers five percent steps only, so the stored value is the step.
    @Test("setClassicOpacity stores the stepped opacity and keeps the other fields")
    func setClassicOpacitySteps() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setClassicOpacity(0.83)
        #expect(draft.current.classicOpacity == 0.85)
        #expect(draft.current.style == Self.greyBar.style)
        #expect(draft.current.classicColor == Self.greyBar.classicColor)
        #expect(draft.current.glassTint == Self.greyBar.glassTint)
        #expect(draft.current.labels == Self.greyBar.labels)
    }

    /// Input: the style of a bar set to glass and then back to classic. Expected: the classic colour, the
    /// opacity and the glass tint are kept across the switch, and the look after the switch is exactly the look
    /// before it. Why: both style branches are kept, so saving one style never drops the other.
    @Test("switching the style keeps both branches and switching back restores them")
    func switchingStyleKeepsBothBranches() {
        var draft = AppearanceDraft(applied: Self.tintedBar)
        draft.setStyle(.glass)
        #expect(draft.current.style == .glass)
        #expect(draft.current.classicColor == Self.grey)
        #expect(draft.current.classicOpacity == 0.75)
        #expect(draft.current.glassTint == Self.blue)
        #expect(draft.current.labels == false)
        draft.setStyle(.classic)
        #expect(draft.current == Self.tintedBar)
    }

    /// Input: a style change, then Restore Defaults. Expected: `current` is `Appearance.defaults` and `applied`
    /// is still the grey bar, so the draft is dirty and can be applied. Why: Restore Defaults only edits the
    /// draft and writes nothing, so the bar keeps its look until Apply.
    @Test("Restore Defaults edits the draft and leaves the applied look alone")
    func restoreDefaultsEditsTheDraftOnly() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setStyle(.glass)
        draft.restoreDefaults()
        #expect(draft.current == Appearance.defaults)
        #expect(draft.applied == Self.greyBar)
        #expect(draft.isDirty)
        #expect(draft.canApply)
        #expect(draft.valueToApply() == Appearance.defaults)
    }

    /// Input: a draft edited by hand into the defaults while the bar shows another look. Expected: Restore
    /// Defaults leaves the draft dirty and leaves `applied` as it was. Why: the draft holds the defaults and the
    /// bar does not, so the pending change is the whole difference between the two.
    @Test("Restore Defaults keeps a draft at the defaults dirty when the bar differs")
    func restoreDefaultsFromADraftAtTheDefaults() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setClassicColor(Self.black)
        draft.setClassicOpacity(1)
        #expect(draft.current == Appearance.defaults)
        #expect(draft.isDirty)
        draft.restoreDefaults()
        #expect(draft.current == Appearance.defaults)
        #expect(draft.applied == Self.greyBar)
        #expect(draft.isDirty)
    }

    /// Input: Revert on a draft edited away from the grey bar. Expected: `current` is back to the applied look,
    /// the draft is clean and both buttons are disabled again. Why: Revert throws the pending change away, so
    /// there is nothing left to apply or to undo.
    @Test("Revert puts the draft back to the applied look and cleans it")
    func revertCleansTheDraft() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setStyle(.glass)
        draft.setClassicOpacity(0.5)
        #expect(draft.isDirty)
        draft.revert()
        #expect(draft.current == Self.greyBar)
        #expect(draft.applied == Self.greyBar)
        #expect(draft.isDirty == false)
        #expect(draft.canApply == false)
        #expect(draft.canRevert == false)
    }

    /// Input: a clean draft and then a dirty one. Expected: nil for the clean draft and `current` for the dirty
    /// one. Why: Apply takes the look to write, and a clean draft holds nothing new to write.
    @Test("the value to apply is nil while the draft is clean")
    func valueToApplyFollowsTheDraft() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        #expect(draft.valueToApply() == nil)
        draft.setLabels(false)
        #expect(draft.valueToApply() == draft.current)
    }

    /// Input: a draft edited into a tinted glass bar and then Apply. Expected: `applied` equals the `current`
    /// the draft held before, the draft is clean and both buttons are disabled. Why: after the bar took the
    /// look, the pending change is gone.
    @Test("Apply makes the draft clean and the applied look the one that was applied")
    func didApplyAdoptsTheCurrent() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setStyle(.glass)
        draft.setGlassTint(Self.blue)
        let pending = draft.current
        draft.didApply()
        #expect(draft.applied == pending)
        #expect(draft.current == pending)
        #expect(draft.isDirty == false)
        #expect(draft.canApply == false)
        #expect(draft.canRevert == false)
        #expect(draft.valueToApply() == nil)
    }

    /// Input: a tint set on a new draft and then the tint set back to nil. Expected: the tint, then nil, each
    /// read back from the draft. Why: untinted glass is stored as no tint, so the draft has to tell a tinted
    /// glass and an untinted one apart.
    @Test("the glass tint round trips between a colour and no colour")
    func glassTintRoundTrips() {
        var draft = AppearanceDraft(applied: Self.greyBar)
        draft.setGlassTint(Self.blue)
        #expect(draft.current.glassTint == Self.blue)
        draft.setGlassTint(nil)
        #expect(draft.current.glassTint == nil)
        // The grey bar is already untinted, so setting the tint back to nil returns the draft to the applied
        // look, and a draft that equals the applied look is clean.
        #expect(draft.isDirty == false)
        var tinted = AppearanceDraft(applied: Self.tintedBar)
        tinted.setGlassTint(nil)
        #expect(tinted.current.glassTint == nil)
        #expect(tinted.isDirty)
    }
}
