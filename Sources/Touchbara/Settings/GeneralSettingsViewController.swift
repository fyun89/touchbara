import AppKit
import TouchbaraSystem

/// The General tab: the rows of the app, one section per feature, stacked in the order the rows appear. Every
/// section is its own file, filled by the lane that owns its rows.
final class GeneralSettingsViewController: NSViewController {
    /// The size of the tab: the width of every tab, and the height of the tallest state of the tab, which is the Bar
    /// block with the Secondary Group shown (the list at its fixed three rows, its Save and Cancel row under the box,
    /// and the holding-fn row), then the Mini screen row with its two lines, then the Dock row. The window keeps this
    /// size while the tab shows on a screen tall enough for it. On a shorter screen the window fits the screen's
    /// visible height and the tab scrolls the rest (`SettingsWindowFit`). 751 pt is the fitting height of that state,
    /// read headlessly with no window shown, in the Dock row's done state, which is the tallest of its three states.
    /// The Dock row adds 73 pt to it in that state: the same state measured 678 pt before the Dock row was added, and
    /// the 694 pt that stood here before was never that measurement. The not-set and working states are 749 pt, since
    /// their caption is 11 pt and the done line is taller. It is a measured height and must be measured again before
    /// release, with the probe's check that the tallest state fits this size. With a group as the Default Group the tab
    /// needs 697 pt in its done state, and the rows of the list do not change either number.
    static let contentSize = NSSize(width: 760, height: 751)

    /// The Bar block: the pop-ups and the list that read the bar's settings through the host and set them. It is
    /// built with the tab and held for the life of the tab, so its answers and its observer of the bar live as long.
    private let bar: BarSettingsSection

    /// The Mini screen row: the checkbox, the side pop-up and the two opacity sliders, which read and write the
    /// saved mini screen settings and report every change. It is built with the tab and held for the life of the
    /// tab, since its controls answer their actions through it and a control keeps its target only weakly.
    private let miniScreen = MiniScreenSettingsSection()

    /// The Updates row: the check button and the box, which start a check and read and write the updater.
    /// It is built with the tab and held for the life of the tab, since its controls answer their actions through it
    /// and a control keeps its target only weakly.
    private let updatesSection: UpdatesSettingsSection

    /// The Dock row: the button that changes the Dock and the caption that says what the Dock is. It is built with the
    /// tab and held for the life of the tab, since its button answers its press through it and a control keeps its
    /// target only weakly.
    private let dockSection: DockSetupSettingsSection

    /// The view of the tab: a scroll view whose document is the General block at the tab's height. On a screen shorter
    /// than the window the tab would need, the window is no taller than the screen and this view scrolls the rest, with
    /// a scroll bar that shows only while the tab is taller than the window. The scroll bars are overlay bars, so the
    /// block keeps its width whether or not one shows.
    private let scroll = NSScrollView()

    /// Builds the tab over `host`, which the Bar block reads the bar's settings from and sets them through, over
    /// `updates`, which the Updates row checks and reads, and over `dock`, the one Dock change of the app, with
    /// `dockPrompt`, which shows the failure alert when a Dock change does not take.
    init(host: BarSettingsHost, updates: UpdateControlling, dock: DockChanger, dockPrompt: DockPrompt) {
        bar = BarSettingsSection(host: host)
        updatesSection = UpdatesSettingsSection(updates: updates)
        dockSection = DockSetupSettingsSection(changer: dock, dockPrompt: dockPrompt)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("GeneralSettingsViewController is created in code only")
    }

    /// Builds the tab as the General block: the Bar block, the Mini screen row, the Dock row and the Updates row in its
    /// form, with the rest of the block below them. The block is the document of the scroll view, which is the view of
    /// the tab, and the document is as tall as the tab, so a window that is shorter than the tab scrolls it.
    override func loadView() {
        let general = GeneralSettingsSection(
            bar: bar, miniScreen: miniScreen, updates: updatesSection, dock: dockSection)
        let document = GeneralDocumentView()
        document.addSubview(general.view)
        general.view.translatesAutoresizingMaskIntoConstraints = false
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = document
        scroll.hasHorizontalScroller = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.autoresizingMask = [.width, .height]
        let clip = scroll.contentView
        NSLayoutConstraint.activate([
            document.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            document.trailingAnchor.constraint(equalTo: clip.trailingAnchor),
            document.topAnchor.constraint(equalTo: clip.topAnchor),
            document.heightAnchor.constraint(equalToConstant: Self.contentSize.height),
            general.view.leadingAnchor.constraint(equalTo: document.leadingAnchor),
            general.view.trailingAnchor.constraint(equalTo: document.trailingAnchor),
            general.view.topAnchor.constraint(equalTo: document.topAnchor),
            general.view.bottomAnchor.constraint(equalTo: document.bottomAnchor)
        ])
        view = scroll
        preferredContentSize = Self.contentSize
    }

    /// The tab comes on screen: the Bar block reads the bar again, the Mini screen row reads the saved settings again,
    /// the Updates row reads its setting again, and the Dock row reads the Dock again, so every row shows what it is
    /// now, since the status menu can change the bar and the mini screen while the window is open. The tab opens at its
    /// top, whatever part of it was in view when it was last left.
    override func viewWillAppear() {
        super.viewWillAppear()
        scrollToTop()
        bar.reload()
        miniScreen.reload()
        updatesSection.reload()
        dockSection.reload()
    }

    /// Puts the top of the tab in view. The document is flipped, so its top is the origin of the clip view.
    func scrollToTop() {
        scroll.contentView.scroll(to: .zero)
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    /// Brings `control` into view when it takes the keyboard focus, so a control below the fold scrolls into view with
    /// the focus. A view outside the tab is left alone, and a control that is already in view does not move the tab.
    func revealControl(_ control: NSView) {
        guard control.isDescendant(of: scroll) else { return }
        _ = control.scrollToVisible(control.bounds)
    }

    /// The control that takes the keyboard focus when `control` asks for it. While the General tab is being chosen, the
    /// tab view gives the focus back to the control it remembers for the tab, and revealing a control below the fold
    /// would scroll the tab down again, so that control gives way to the first control of the tab, which is in view at
    /// the top. Any other request is granted as it is, so a Tab to a control below the fold still reveals it.
    func grantedFocus(for control: NSView, duringChoice: Bool) -> NSView {
        guard duringChoice, control.isDescendant(of: scroll), !isInView(control) else {
            return control
        }
        guard let first = firstControl() else {
            Log.app.error(
                "The General tab has no first control to take the focus from a control below the fold")
            return control
        }
        return first
    }

    /// True when all of `control` is in the part of the tab that shows now. A control with any part below the fold is
    /// not in view, since revealing it would scroll the tab to show all of it.
    private func isInView(_ control: NSView) -> Bool {
        let frame = control.convert(control.bounds, to: scroll.documentView)
        return scroll.contentView.bounds.contains(frame)
    }

    /// The first control of the tab in the order its views are stacked, which is the Default Group pop-up, since the Bar
    /// block is the first block of the tab. A text field is a label, which takes the focus only to copy its text, so it
    /// is not a control.
    private func firstControl() -> NSView? {
        firstControl(in: scroll.documentView)
    }

    /// The first control among the visible views under `view`, searched depth first in the order of the stack.
    private func firstControl(in view: NSView?) -> NSView? {
        for subview in view?.subviews ?? [] where !subview.isHidden {
            if subview is NSControl, !(subview is NSTextField), subview.acceptsFirstResponder {
                return subview
            }
            if let found = firstControl(in: subview) {
                return found
            }
        }
        return nil
    }
}

/// The document of the General tab's scroll view. It is flipped, so the top of the block is the origin of the clip view
/// and a tab that opens at its top shows the first row first.
private final class GeneralDocumentView: NSView {
    override var isFlipped: Bool { true }
}

/// The General tab answers the question of the apps list, the one change it holds. Its members are the list's: the held
/// changes, Save, Cancel and the line the list shows, so the rules of the list stay in the list.
extension GeneralSettingsViewController: SettingsDraftHolding {
    /// True while the apps list holds a change that Save has not written.
    var hasUnappliedDraft: Bool {
        bar.appChoices.hasHeldChanges
    }

    /// Saves the apps list, and answers true when no stop stands afterwards, so leaving may go on. While a stop stands
    /// the answer is false, and the list shows its line.
    func applyDraft() -> Bool {
        bar.appChoices.save()
    }

    /// Throws the held changes away, so the list shows the file again. A standing stop stays, so the next leave asks.
    func discardDraft() {
        bar.appChoices.cancel()
    }

    /// The line the last save left when it did not finish, which says why the changes are not in the file, or nil.
    var lastApplyLine: String? {
        bar.appChoices.lastSaveLine
    }

    /// The question about the apps list: "Save changes to the apps list?", with "Save" first.
    var leaveQuestion: SettingsLeaveQuestion {
        SettingsLeaveQuestion(
            title: LeaveAlertWords.appChoicesTitle, body: LeaveAlertWords.appChoicesBody, firstButton: "Save")
    }
}
