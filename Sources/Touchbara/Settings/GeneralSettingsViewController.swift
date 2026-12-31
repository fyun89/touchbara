import AppKit

/// The General tab: the rows of the app, one section per feature, stacked in the order the rows appear. Every
/// section is its own file, filled by the lane that owns its rows.
final class GeneralSettingsViewController: NSViewController {
    /// The size of the tab: the width of every tab, and the height of the tallest state of the tab, which is
    /// the Bar block with the Secondary Group shown (the list at its fixed three rows, its Save and Cancel
    /// row under the box, and the holding-fn row), then the Mini screen row with its two lines. The window keeps
    /// this size while the tab shows. 654 pt was the measured height of the built tab at this width, read
    /// headlessly with no window shown, before the Mini screen row grew its second line; 694 pt is the computed
    /// height with that line: 28 + 8 + 4 pt, the slider line with its tick marks, the gap between the two
    /// lines, and the few points the first line grows because a slider is taller than the pop-up. It is a
    /// computed height and must be measured again before release. With a group as the
    /// Default Group the tab needs 600 pt, and the rows of the list do not change either number.
    static let contentSize = NSSize(width: 760, height: 694)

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

    /// Builds the tab over `host`, which the Bar block reads the bar's settings from and sets them through, and over
    /// `updates`, which the Updates row checks and reads.
    init(host: BarSettingsHost, updates: UpdateControlling) {
        bar = BarSettingsSection(host: host)
        updatesSection = UpdatesSettingsSection(updates: updates)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("GeneralSettingsViewController is created in code only")
    }

    /// Builds the tab as one vertical stack: the General block with the Bar block and the Mini screen row in its form, then
    /// the Dock section.
    override func loadView() {
        let general = GeneralSettingsSection(bar: bar, miniScreen: miniScreen, updates: updatesSection)
        let sections: [SettingsSection] = [general, DockSettingsSection()]
        let stack = NSStackView(views: sections.map { $0.view })
        stack.orientation = .vertical
        // The Dock section is empty until the Dock lane fills it, so it adds no gap below the General block.
        stack.setCustomSpacing(0, after: general.view)
        let view = NSView()
        view.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.topAnchor),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        self.view = view
        preferredContentSize = Self.contentSize
    }

    /// The tab comes on screen: the Bar block reads the bar again, the Mini screen row reads the saved settings again,
    /// and the Updates row reads its setting again, so every row shows what it is now, since the status
    /// menu can change the bar and the mini screen while the window is open.
    override func viewWillAppear() {
        super.viewWillAppear()
        bar.reload()
        miniScreen.reload()
        updatesSection.reload()
    }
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
