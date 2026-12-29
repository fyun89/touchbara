import Foundation

/// Which group the bar shows, and the auto-return clock of the temporary view it shows, which is any
/// view that is not the main view. Holding fn shows the group the caller's choice names, or steps forward
/// through the groups for the next-group choice, and never moves the selection. A group that left the list
/// does not rewrite `selected` by itself: `effectiveSelected` falls back to the first group of the list.
/// `viewsChanged` is the one view change that rewrites it: the bar returns to the new main view when the view
/// on screen was main, the main view's key changed, the app view on screen changed its app, or the view on
/// screen left the list. The state reads no clock and stores no main view: the caller passes the second it
/// means to every timer call, and the main view to every call that needs one.
public struct GroupModeState: Equatable, Sendable {
    /// The group chosen with the switch button or the menu.
    public private(set) var selected: GroupID
    /// Whether fn is held now.
    public private(set) var isFnHeld: Bool
    /// The auto-return clock of the view on screen. A clock nothing started never returns a view alone.
    public private(set) var returnTimer: ReturnTimer

    /// Builds the state for `selected`, which fn steps away from only while it is held, and with
    /// `returnTimer` as its auto-return clock, a fresh one unless the caller gives it a timer of its own.
    public init(selected: GroupID, isFnHeld: Bool = false, returnTimer: ReturnTimer = ReturnTimer()) {
        self.selected = selected
        self.isFnHeld = isFnHeld
        self.returnTimer = returnTimer
    }

    /// The group that counts as selected. That is `selected` while it is in `groups`, and the first group
    /// otherwise. With no groups at all `selected` stands, so the bar shows what it was given.
    public func effectiveSelected(in groups: [GroupID]) -> GroupID {
        guard let first = groups.first else { return selected }
        return groups.contains(selected) ? selected : first
    }

    /// The group on screen now. With fn up it is `effectiveSelected`. With fn held and two or more groups,
    /// it is the group `choice` names when `groups` holds it, and otherwise the group after
    /// `effectiveSelected` for the next-group choice, wrapping from the last group to the first. A group
    /// choice that `groups` lacks shows what fn up shows. With no groups or with one group, fn has nothing
    /// to show, so the same group shows.
    public func visible(in groups: [GroupID], choice: FnHoldChoice) -> GroupID {
        let current = effectiveSelected(in: groups)
        guard isFnHeld, groups.count > 1 else { return current }
        switch choice {
        case .group(let chosen):
            return groups.contains(chosen) ? chosen : current
        case .nextGroup:
            guard let index = groups.firstIndex(of: current) else { return current }
            return Self.stepped(groups, from: index, by: 1)
        }
    }

    /// Where the switch button goes: the group after `effectiveSelected`, wrapping from the last group to
    /// the first. Nil with fewer than two groups, where there is nothing to switch to. fn never changes it.
    public func nextGroup(in groups: [GroupID]) -> GroupID? {
        let current = effectiveSelected(in: groups)
        guard groups.count > 1, let index = groups.firstIndex(of: current) else { return nil }
        return Self.stepped(groups, from: index, by: 1)
    }

    /// Whether a tap on the on-bar group switch does anything. It does not while fn is held, since fn already
    /// decides what the bar shows and the switch has nothing to add.
    public var acceptsSwitchPress: Bool { !isFnHeld }

    /// Makes `id` the selected group, as the switch button and the menu do, and touches nothing else.
    public mutating func select(_ id: GroupID) {
        selected = id
    }

    /// Makes `id` the group on screen, whatever fn is doing, and changes nothing when `id` is not in
    /// `groups`. With fn up, with one group, or with a group choice, the selection becomes `id`. Under a
    /// group choice the chosen group still shows while fn is held, and `id` shows once fn is let go. With
    /// fn held, two or more groups and the next-group choice, the selection becomes the group before `id`,
    /// so fn still steps on to `id`.
    public mutating func show(_ id: GroupID, in groups: [GroupID], choice: FnHoldChoice) {
        guard let index = groups.firstIndex(of: id) else { return }
        guard isFnHeld, groups.count > 1, choice == .nextGroup else {
            selected = id
            return
        }
        selected = Self.stepped(groups, from: index, by: -1)
    }

    /// Sets whether fn is held, which changes what the bar shows and never the selection. The auto-return
    /// clock is left alone: a caller that wants fn to hold the return too passes `setFnHeld(_:now:)`.
    public mutating func setFnHeld(_ held: Bool) {
        isFnHeld = held
    }

    /// Whether the view on screen is a temporary one, which is any view that is not the main view: the
    /// group the bar is on, `effectiveSelected`, is not `main`. fn does not matter, since the bar is on
    /// the group it selected whatever fn does.
    public func isTemporary(main: GroupID, in groups: [GroupID]) -> Bool {
        effectiveSelected(in: groups) != main
    }

    /// Brings the timer in step with the view on screen and with the policy of the config. Call it after
    /// every change of `selected`, of the groups or of the config. A changed policy acts first, so the
    /// countdown starts with the new settings; then a temporary view is started, which does nothing while
    /// it already runs, and the main view ends the run, since it has nothing to return.
    public mutating func sync(
        main: GroupID, in groups: [GroupID], policy: ReturnPolicy, now: TimeInterval
    ) {
        if policy != returnTimer.policy {
            returnTimer.setPolicy(policy, at: now)
        }
        if isTemporary(main: main, in: groups) {
            returnTimer.start(at: now)
        } else {
            returnTimer.stop()
        }
    }

    /// Brings the state in step with a change of the view list, from `old` to `new`: a focus change, a take-over
    /// change, a new main view or a removed group. A held slider is let go first, as no press. The bar goes to
    /// `new.main` and the countdown stops when the view the bar is on was the old main view, when the main view
    /// changed key, when that view was the app view and its app changed, or when that view is no longer in the new
    /// list. Otherwise the view and its countdown are kept. Then `sync` brings the timer in step with `policy`.
    public mutating func viewsChanged(
        from old: BarViews, to new: BarViews, policy: ReturnPolicy, now: TimeInterval
    ) {
        sliderLetGo(now: now)
        let shown = effectiveSelected(in: old.ids)
        let shownWasMain = shown == old.main
        let mainKeyChanged = old.mainKey != new.mainKey
        let appViewAppChanged = shown == GroupID.appView && old.appKey != new.appKey
        let shownGone = !new.ids.contains(shown)
        if shownWasMain || mainKeyChanged || appViewAppChanged || shownGone {
            returnToMain(main: new.main, in: new.ids)
        }
        sync(main: new.main, in: new.ids, policy: policy, now: now)
    }

    /// A press on the bar, which is what the switch button, the pin and a menu tap do. The press acts on
    /// the timer, and a press that reaches the click limit sends the state back to `main`. Returns the
    /// outcome, so the caller can redraw on it.
    @discardableResult
    public mutating func pressed(
        counted: Bool, main: GroupID, in groups: [GroupID], now: TimeInterval
    ) -> ReturnOutcome {
        let outcome = returnTimer.press(counted: counted, at: now)
        return finish(outcome, main: main, in: groups)
    }

    /// A finger or a pointer went down on a slider, which holds the return of a temporary view while the
    /// finger stays on it.
    public mutating func sliderPressed(now: TimeInterval) {
        returnTimer.setPaused(.slider, true, at: now)
    }

    /// The finger left a slider: the pause ends and the release counts as one press, so the view goes back
    /// when that press reaches the click limit. Returns the outcome, so the caller can redraw on it.
    @discardableResult
    public mutating func sliderReleased(
        main: GroupID, in groups: [GroupID], now: TimeInterval
    ) -> ReturnOutcome {
        let outcome = returnTimer.releaseSlider(at: now)
        return finish(outcome, main: main, in: groups)
    }

    /// A finger left a slider while fn is held or the Edit Bar is open: only the slider pause ends. The
    /// release counts as no press, so nothing is counted and the view never returns by it, and the pause
    /// that is left still holds the countdown. A state with no `.slider` pause is left exactly as it was,
    /// the countdown and the presses counted with it.
    public mutating func sliderLetGo(now: TimeInterval) {
        guard returnTimer.pauses.contains(.slider) else { return }
        returnTimer.setPaused(.slider, false, at: now)
    }

    /// Whether the pointer is on the bar now, which holds the return of a temporary view while it is there.
    public mutating func setPointerOnBar(_ on: Bool, now: TimeInterval) {
        returnTimer.setPaused(.pointer, on, at: now)
    }

    /// Whether the Edit Bar is open, which holds the return of a temporary view while the user works in it.
    public mutating func setEditing(_ on: Bool, now: TimeInterval) {
        returnTimer.setPaused(.editing, on, at: now)
    }

    /// Whether the group picker is open, which holds the return of a temporary view while the picker is on
    /// screen: a temporary view never returns while it is open, and closing it starts the whole return time
    /// again.
    public mutating func setPickerOpen(_ open: Bool, now: TimeInterval) {
        returnTimer.setPaused(.picker, open, at: now)
    }

    /// Sets whether fn is held, which changes what the bar shows and never the selection, and holds the
    /// return of a temporary view while fn is held.
    public mutating func setFnHeld(_ held: Bool, now: TimeInterval) {
        isFnHeld = held
        returnTimer.setPaused(.fn, held, at: now)
    }

    /// The clock tick. A temporary view goes back to the main view once its countdown has run out, and any
    /// other tick leaves the view as it is. Returns the outcome, so the caller can redraw on it.
    @discardableResult
    public mutating func tick(main: GroupID, in groups: [GroupID], now: TimeInterval) -> ReturnOutcome {
        guard returnTimer.hasExpired(at: now) else { return .stay }
        returnToMain(main: main, in: groups)
        return .returnToMain
    }

    /// Shows `main` again: it becomes the selected group and the clock is cleared. The pauses of the timer
    /// stay as they are, since the pointer can still be on the bar after the view went back, and fn is not
    /// touched.
    public mutating func returnToMain(main: GroupID, in groups: [GroupID]) {
        selected = main
        returnTimer.stop()
    }

    /// The group `steps` away from `index` in the cycle of `groups`, the one home of the wrapping rule:
    /// forward past the last group lands on the first, and back before the first lands on the last. `steps`
    /// is one forward and minus one back, and `index` is a position of `groups`.
    private static func stepped(_ groups: [GroupID], from index: Int, by steps: Int) -> GroupID {
        precondition(groups.indices.contains(index), "a cycle step needs a position in the groups")
        // Adding the count keeps the sum positive, so the modulo wraps back before the first group too.
        let position = (index + steps + groups.count) % groups.count
        return groups[position]
    }

    /// The one home of what a timer answer does: a `.returnToMain` outcome sends the state back to `main`,
    /// and the outcome itself is handed back so the caller can redraw on it.
    private mutating func finish(
        _ outcome: ReturnOutcome, main: GroupID, in groups: [GroupID]
    ) -> ReturnOutcome {
        if outcome == .returnToMain {
            returnToMain(main: main, in: groups)
        }
        return outcome
    }
}
