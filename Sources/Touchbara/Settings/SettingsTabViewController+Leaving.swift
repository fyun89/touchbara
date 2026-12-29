import AppKit
import TouchbaraSystem

/// Leaving the tabs: the question the user is asked when a change of theirs has not reached the bar.
/// Three tabs can hold one: the Functions tab, whose draft has changes that are not saved, the Appearance tab, whose
/// look has changes that are not applied, and the General tab, whose apps list has changes that are not saved.
/// Switching tab or closing the window goes on at once while none holds one;
/// with one, a sheet on the window asks what to do and the leaving waits for its answer. The same question is asked
/// from the Settings window when it is closed. Main thread only.
extension SettingsTabViewController {
    /// The draft holder of the tab that shows now: the view controller of the selected tab item, when its index is
    /// usable and that controller holds a draft. The Appearance and General tabs are the holders, so nil is the answer
    /// for every other tab and for no tab at all, which is how a caller knows there is nothing to ask about.
    func shownDraftHolder() -> SettingsDraftHolding? {
        let index = selectedTabViewItemIndex
        guard tabViewItems.indices.contains(index) else { return nil }
        return tabViewItems[index].viewController as? SettingsDraftHolding
    }

    /// True while a change of the user has not reached the bar, which is when leaving has to ask: the Functions draft
    /// has changes that are not saved, or a holder of an unapplied change is there to ask about (see `leavingHolder`).
    var needsLeaveQuestion: Bool {
        functions.hasUnsavedChanges || leavingHolder() != nil
    }

    /// Which kind of sheet the Settings window shows now, for the quit rule. `.none` when the window
    /// has no sheet; `.leaveQuestion` while a leave question is open; `.buttonBuilder(hasChanges:)` while
    /// the Functions tab's button sheet is open, with `hasChanges` read from it; any other sheet, such as a
    /// delete alert, the licence or a group removal question, is `.harmless`. Nothing is built here: only
    /// what the window and the tabs already hold are read.
    var quitSheet: QuitSheet {
        guard view.window?.attachedSheet != nil else { return .none }
        if isAskingToLeave {
            return .leaveQuestion
        }
        if let sheet = functionsTab()?.buttonSheet {
            return .buttonBuilder(hasChanges: sheet.hasChanges)
        }
        return .harmless
    }

    /// The Functions tab of the window, the first tab item whose view controller is one, or nil when no
    /// tab item holds one. It is found by type and not by index, since only this tab holds a button sheet.
    private func functionsTab() -> FunctionsSettingsViewController? {
        for item in tabViewItems {
            if let tab = item.viewController as? FunctionsSettingsViewController {
                return tab
            }
        }
        return nil
    }

    /// The apps list's holder: the General tab, found by type, since the list keeps its changes whichever tab shows, so a
    /// quit asks about it from any tab. Nil when no tab item holds one.
    func appChoicesHolder() -> SettingsDraftHolding? {
        for item in tabViewItems {
            if let tab = item.viewController as? GeneralSettingsViewController {
                return tab
            }
        }
        return nil
    }

    /// The holder a leave asks about: the tab that shows, when it holds an unapplied change, and otherwise the apps
    /// list. The list keeps a standing stop after its Discard, so the next leave from any tab asks about it. Nil when
    /// neither holds one.
    private func leavingHolder() -> SettingsDraftHolding? {
        if let shown = shownDraftHolder(), shown.hasUnappliedDraft {
            return shown
        }
        if let list = appChoicesHolder(), list.hasUnappliedDraft {
            return list
        }
        return nil
    }

    /// Asks before leaving while a change has not reached the bar, and runs `proceed` once the change is settled: at
    /// once while nothing is held, and otherwise after the answer. The Functions question comes first, since the
    /// Functions draft holds the file while it has changes; the question of the tab that shows is that tab's own,
    /// or the apps list's when only the list holds one. Before that sheet opens, the General tab is shown when the
    /// question is about the apps list's standing stop, so the line that says why a save did not finish is on screen
    /// with the question (see `showGeneralTabIfStopIsAsked`). Both sheets open on `window`, since a sheet belongs to
    /// the window it blocks, and an answer that leaves a change unsettled keeps the user where they are. An open name
    /// edit of the Functions tab ends first, so a name still being typed is asked about like any other change.
    func confirmLeaving(on window: NSWindow, then proceed: @escaping () -> Void) {
        functions.settlePendingEdit()
        if functions.hasUnsavedChanges {
            askAboutFunctions(on: window, then: proceed)
            return
        }
        guard let holder = leavingHolder() else {
            proceed()
            return
        }
        showGeneralTabIfStopIsAsked(holder: holder)
        isAskingToLeave = true
        leaveAlert(for: holder).beginSheetModal(for: window) { [weak self] response in
            // The flag goes first, since answering can ask the next question, which sets it again.
            self?.isAskingToLeave = false
            self?.answerLeaving(response, holder: holder, then: proceed)
        }
    }

    /// The Functions question, "Save changes to the bar?": Save writes the draft and goes on only when the save left
    /// nothing to answer, since a save that went to a draft file beside the config or that failed keeps the user here
    /// and the tab says why; Discard puts the draft back and goes on; Keep Editing stays where the user is. Going on
    /// asks again, so a look that the shown tab still holds is asked about before the leaving goes through.
    private func askAboutFunctions(on window: NSWindow, then proceed: @escaping () -> Void) {
        let session = functions
        isAskingToLeave = true
        FunctionsLeaveSheet.present(on: window) { [weak self] answer in
            // The flag goes first, since answering can ask the next question, which sets it again.
            self?.isAskingToLeave = false
            switch answer {
            case .save:
                if session.save() {
                    self?.confirmLeaving(on: window, then: proceed)
                }
            case .discard:
                session.revert()
                self?.confirmLeaving(on: window, then: proceed)
            case .keepEditing:
                break
            }
        }
    }

    /// Shows the General tab before the apps list's question, when the question is about that list and a stop stands:
    /// the line under the list says why the last save did not finish, and it draws only on the General tab, so a
    /// question that comes from another tab shows the user nothing there. The General tab is the holder of the
    /// question and only then, and only when it is not the tab that shows already. The choice is the window's own, so
    /// it goes through `selectWithoutAsking` and no question comes back around, and the toolbar is lit on General at
    /// once. What the answer then does: Keep Editing stays on General with its caption visible, Discard goes on to the
    /// tab the user asked for, and a Save the list refuses stays on General. A window closed from another tab lands on
    /// General the same way before its question. Every other question is left alone: the look of the Appearance tab,
    /// a question about the list with no stop standing, and a General tab already showing.
    private func showGeneralTabIfStopIsAsked(holder: SettingsDraftHolding) {
        guard holder === appChoicesHolder(), holder.lastApplyLine != nil else { return }
        // The General tab item is found the way `appChoicesHolder()` finds the apps list: by type, not by index.
        guard let general = tabViewItems.first(where: { $0.viewController is GeneralSettingsViewController })
        else {
            return
        }
        guard general !== tabView.selectedTabViewItem else { return }
        selectWithoutAsking(general, in: tabView)
        highlightShownTab(on: tabView)
    }

    /// The question of `holder`, in the words the holder gives: its first button answers Return and puts the
    /// change in place, "Discard" second, which has no key of its own and so is chosen by a click alone, and "Keep
    /// Editing" last with Esc, the key that stays here. The order and the keys come from the shared builder, so this
    /// question looks like the Functions question and the quit alerts. The style is informational, since the question
    /// is a normal step of the tab and not a warning.
    private func leaveAlert(for holder: SettingsDraftHolding) -> NSAlert {
        let question = holder.leaveQuestion
        return LeaveAlertBuilder.make(
            title: question.title, body: question.body, firstButton: question.firstButton)
    }

    /// One answer of a holder's question: the first button writes the change and leaves only when the holder is clean
    /// afterwards, so a change the app refuses keeps the user here; Discard throws the change away and leaves; Keep
    /// Editing, Esc and any code this sheet cannot give answer with leave the tab exactly as it is.
    private func answerLeaving(
        _ response: NSApplication.ModalResponse, holder: SettingsDraftHolding,
        then proceed: @escaping () -> Void
    ) {
        switch response {
        case .alertFirstButtonReturn:
            if holder.applyDraft() {
                proceed()
            }
        case .alertSecondButtonReturn:
            holder.discardDraft()
            proceed()
        default:
            // Keep Editing, or any other code: nothing is written and nothing is thrown away.
            break
        }
    }
}
