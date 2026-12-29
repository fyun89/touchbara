import AppKit
import TouchbaraCore

/// The Width control of the selected item: the stepper and the Auto button in the Selected item row. The control
/// reads its answers from `WidthControl` and the draft, and every press is turned into one resize of the draft by the
/// pure rule of Core, so the tab holds no rule of its own. A refused resize reaches the status line through the
/// draft's message. Main thread only.
extension FunctionsSettingsViewController {
    /// The width control of the item the Displayed list holds selected, read from the draft, or nil when no movable
    /// row is selected or no draft is loaded.
    func currentWidthControl() -> WidthControl? {
        guard let id = selectedDisplayedID(), let draft = session.draft.session else { return nil }
        return WidthControl(session: draft, id: id)
    }

    /// Shows the width control of the selected item in the Selected item row, from the draft as it is now.
    func refreshWidthControls() {
        controls.selectedItemRow.widthControls.apply(currentWidthControl())
    }

    /// Gives the stepper and the Auto button their handlers, since the Width control is built by its own class.
    func wireWidthControls() {
        let widths = controls.selectedItemRow.widthControls
        widths.stepper.target = self
        widths.stepper.action = #selector(FunctionsSettingsViewController.widthStepperPressed)
        widths.autoButton.target = self
        widths.autoButton.action = #selector(FunctionsSettingsViewController.autoWidthPressed)
    }

    /// One press of the stepper's arrow: the stepper shows one unit away from the units the item holds, and the rule
    /// of Core turns that step into the units to write, or into nothing when the press is at an end. The stepper is set
    /// back from the draft afterwards, so a refused press, which the draft reports without a redraw, leaves the stepper
    /// showing the units the item really has.
    @objc func widthStepperPressed() {
        defer { refreshWidthControls() }
        guard let id = selectedDisplayedID(), let control = currentWidthControl() else { return }
        let shown = controls.selectedItemRow.widthControls.stepperValue
        guard let step = control.step(toStepperValue: shown),
            let units = control.targetUnits(for: step)
        else { return }
        session.draft.resize(id, units: units)
    }

    /// The Auto button: takes the explicit width of the selected item back out, so the item takes the default width of
    /// its kind. The draft refuses it with its own note when the bar has no room for that width.
    @objc func autoWidthPressed() {
        defer { refreshWidthControls() }
        guard let id = selectedDisplayedID() else { return }
        session.draft.resize(id, units: nil)
    }
}
