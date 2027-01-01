import AppKit
import TouchbaraCore
import TouchbaraSystem

/// The failure alert of the Dock row: a sheet on the window the row was in when its change started, or an app-modal
/// alert when that window is nil. `DockPrompt` shows it, and the probe records it.
protocol DockFailureAlerting: AnyObject {
    func showFailure(on window: NSWindow?)
}

extension DockPrompt: DockFailureAlerting {}

/// The Dock row of the General tab: the button "Change Dock", a spinner beside it while the change runs, and the
/// caption under the button. The caption is the not-set words, or, once the Dock is hidden at the bottom, a green
/// check with the done words. The row reads the Dock through the app's one `DockChanger`, when the tab appears and
/// once a second while the Settings window is on screen, so a change made in System Settings moves the row without
/// reopening the window. A change that does not take shows the failure alert as a sheet on the Settings window that the
/// row was in when the change started. The row then shows Failed: the button is enabled again, and its next press
/// retries the change even when the Dock already reads as set. Main thread only.
final class DockSetupSettingsSection: NSObject, SettingsSection {
    /// The space between the button and the spinner, and between the button and the caption: 8 pt, as the General form
    /// keeps between a control and the words beside it.
    private static let gap: CGFloat = 8
    /// The space between the green check and its words: 6 pt.
    private static let markGap: CGFloat = 6
    /// The point size of the green check, which sits beside its words.
    private static let markPointSize: CGFloat = 13
    /// The time between two reads of the Dock while the Settings window is on screen, in seconds.
    private static let watchInterval: TimeInterval = 1

    /// The one Dock change of the app, which the button starts and which tells whether a change is under way.
    private let changer: DockChanger
    /// The prompt that shows the failure alert when a change does not take, as a sheet on the Settings window.
    private let dockPrompt: any DockFailureAlerting

    /// The row's view: the button and the spinner in one line, and the caption under them.
    let view: NSView

    /// The button that starts the change. It is dimmed while the Dock is set and while a change runs.
    private let button = NSButton(title: DockWords.changeDock, target: nil, action: nil)
    /// The spinner that runs while a change is under way. It is hidden at all other times.
    private let spinner = NSProgressIndicator()
    /// The not-set caption, in the secondary colour. It shows in the not-set and working states.
    private let notSetCaption = NSTextField(labelWithString: DockWords.notSetCaption)
    /// The green check that goes before the done words. It is not an accessible element: the words carry the state.
    private let doneMark = NSImageView()
    /// The done words, in the label colour. They show in the done state, beside the green check.
    private let doneCaption = NSTextField(labelWithString: DockWords.doneCaption)
    /// The green check and the done words in one line, which shows in the done state.
    private let doneLine: NSStackView
    /// Whether the last change ended without taking while the Dock still reads as set, which the row shows as Failed. A
    /// read that finds the Dock not set clears it, so a Dock that is set again later shows as done.
    private var lastChangeFailed = false
    /// Reads the Dock again every second while the window is on screen. It is set at the end of `init`, and it is freed
    /// with the section, which stops it.
    private var watcher: RepeatingTimer?

    /// Builds the row over `changer`, the one Dock change of the app, and over `dockPrompt`, which shows the failure
    /// alert. The row shows the Dock as it stands now, and starts the watch that keeps it current.
    init(changer: DockChanger, dockPrompt: any DockFailureAlerting) {
        self.changer = changer
        self.dockPrompt = dockPrompt
        doneLine = Self.stack(.horizontal, [doneMark, doneCaption], spacing: Self.markGap)
        let line = Self.stack(.horizontal, [button, spinner], spacing: Self.gap)
        let caption = Self.stack(.vertical, [notSetCaption, doneLine], spacing: 0)
        let row = DockRowView(views: [line, caption])
        row.orientation = .vertical
        row.alignment = .leading
        row.spacing = Self.gap
        row.wrappingCaption = notSetCaption
        view = row
        super.init()
        configureControls()
        row.wrappingDoneCaption = doneCaption
        row.doneLeadingSpace = doneMark.intrinsicContentSize.width + Self.markGap
        reload()
        watcher = RepeatingTimer(interval: Self.watchInterval) { [weak self] in
            self?.watchDock()
        }
    }

    /// A stack of `views` along `orientation`, with `spacing` between them. A horizontal stack lines its views up by
    /// their centres, and a vertical stack by their leading edges.
    private static func stack(
        _ orientation: NSUserInterfaceLayoutOrientation, _ views: [NSView], spacing: CGFloat
    ) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = orientation
        stack.alignment = orientation == .horizontal ? .centerY : .leading
        stack.spacing = spacing
        return stack
    }

    /// Sets the controls: the button answers the press and names itself to VoiceOver, the spinner gets its label, the
    /// check gets its symbol and colour, and the words of the caption take their colours. Both captions wrap, with no
    /// line limit, so that a narrow row wraps their words instead of cutting them.
    private func configureControls() {
        button.bezelStyle = .rounded
        button.target = self
        button.action = #selector(changePressed(_:))
        button.setAccessibilityLabel(DockWords.changeDock)
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        spinner.setAccessibilityLabel(DockWords.changingLabel)
        notSetCaption.lineBreakMode = .byWordWrapping
        notSetCaption.maximumNumberOfLines = 0
        notSetCaption.font = NSFont.systemFont(ofSize: 11)
        notSetCaption.textColor = .secondaryLabelColor
        doneMark.image = Self.checkImage()
        doneMark.contentTintColor = .systemGreen
        doneMark.setAccessibilityElement(false)
        doneCaption.textColor = .labelColor
        doneCaption.lineBreakMode = .byWordWrapping
        doneCaption.maximumNumberOfLines = 0
    }

    /// The green check: the filled check-in-circle symbol at 13 pt, as a template image so that its colour is the tint.
    /// Nil only when the system has no symbol of that name.
    private static func checkImage() -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: markPointSize, weight: .regular)
        let symbol = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)
        let image = symbol?.withSymbolConfiguration(configuration)
        image?.isTemplate = true
        return image
    }

    /// Shows the row as the Dock and the change stand now. The General tab calls this when it appears, and the section
    /// calls it on its own timer while the Settings window is on screen. A read that finds the Dock not set ends the
    /// Failed state.
    func reload() {
        let isSet = changer.isSetNow()
        lastChangeFailed = DockRowState.failedAfterRead(lastChangeFailed, dockIsSet: isSet)
        show(DockRowState.of(isSet: isSet, isWorking: changer.isWorking, lastChangeFailed: lastChangeFailed))
    }

    /// Shows one state. The button is enabled only while the Dock is not set, and it names the done words to VoiceOver
    /// once the Dock is set, so it says why it is dimmed. The spinner runs only while a change is under way. The done
    /// line shows only in the done state, and the not-set caption in every other state.
    private func show(_ state: DockRowState) {
        button.isEnabled = state == .notSet
        button.setAccessibilityValue(state == .done ? DockWords.doneCaption : nil)
        spinner.isHidden = state != .working
        if state == .working {
            spinner.startAnimation(nil)
        } else {
            spinner.stopAnimation(nil)
        }
        notSetCaption.isHidden = state == .done
        doneLine.isHidden = state != .done
    }

    /// The button was pressed: the change starts, and the row shows it as working until the change ends. A press in the
    /// Failed state retries the change, which writes and restarts the Dock even when it already reads as set. A change
    /// that is already under way is not started again, so the row only reads the state again.
    @objc private func changePressed(_ sender: NSButton) {
        guard !changer.isWorking else {
            reload()
            return
        }
        let window = sender.window
        let ended: (Bool) -> Void = { [weak self] succeeded in
            self?.changeEnded(succeeded: succeeded, over: window)
        }
        if lastChangeFailed {
            changer.retry(completion: ended)
        } else {
            changer.change(completion: ended)
        }
        reload()
    }

    /// The change has ended. A change that did not take leaves the row Failed, and the row reads the Dock again. The
    /// failure alert goes on the window the row was in when the change started, as a sheet while that window is on
    /// screen, even when the tab was switched away during the change.
    private func changeEnded(succeeded: Bool, over window: NSWindow?) {
        lastChangeFailed = !succeeded
        reload()
        guard !succeeded else { return }
        dockPrompt.showFailure(on: onScreen(window))
    }

    /// The window when it is on screen, or nil. A sheet can only be seen on a window that is up, so the failure alert
    /// is a sheet only then, and otherwise an alert of its own.
    private func onScreen(_ window: NSWindow?) -> NSWindow? {
        guard let window, window.isVisible else { return nil }
        return window
    }

    /// The timer's tick: the row reads the Dock again while the Settings window is on screen. A window that is closed
    /// or hidden is not read, so the timer costs nothing while no one can see the row.
    private func watchDock() {
        guard onScreen(view.window) != nil else { return }
        reload()
    }
}

/// The view of the Dock row: the button line and the caption under it. It gives the captions the width this view is
/// laid out at, so they wrap to the form column (UX spec 3.2) and do not run past it. The done words sit beside the
/// green check, so they wrap to the width that is left after the check and its gap.
private final class DockRowView: NSStackView {
    /// The not-set caption, which wraps to the width of this view.
    weak var wrappingCaption: NSTextField?
    /// The done words, which wrap to the width of this view less `doneLeadingSpace`.
    weak var wrappingDoneCaption: NSTextField?
    /// The space the green check and its gap take before the done words, in points.
    var doneLeadingSpace: CGFloat = 0

    override func layout() {
        super.layout()
        wrap(wrappingCaption, toWidth: bounds.width)
        wrap(wrappingDoneCaption, toWidth: bounds.width - doneLeadingSpace)
    }

    /// Sets the width a caption wraps to. Setting a width makes AppKit size the caption again, so a width that is
    /// already set is left alone, which keeps layout from repeating itself. A width below zero is clamped to zero.
    private func wrap(_ caption: NSTextField?, toWidth width: CGFloat) {
        let wrapWidth = max(0, width)
        guard let caption, caption.preferredMaxLayoutWidth != wrapWidth else { return }
        caption.preferredMaxLayoutWidth = wrapWidth
    }
}
