import AppKit
import TouchbaraCore

/// The icon popover of the button sheet: it opens below the Icon row and holds the search, the kind row, the
/// grid and the colour row. A choice of an icon closes it, a colour keeps it open, and Escape or a click
/// outside closes it with nothing changed. Main thread only.
final class IconPopover {
    /// Called with what the person picked, after the popover has closed for an icon.
    var onPick: ((IconPick) -> Void)?
    /// Called when Picture… is chosen, after the popover has closed.
    var onChoosePicture: (() -> Void)?
    /// Called when Custom… is chosen, after the popover has closed.
    var onChooseCustomColour: (() -> Void)?

    /// The size of the popover, in points (about 300 by 380).
    static let size = NSSize(width: 300, height: 380)

    /// The popover that shows the content, and the content it shows.
    private let popover = NSPopover()
    private let content = IconPopoverView()

    /// Builds the popover around its content. The content reports each choice, Picture… and Escape here.
    init() {
        let controller = NSViewController()
        controller.view = content
        popover.contentViewController = controller
        popover.contentSize = Self.size
        popover.behavior = .transient
        content.onPick = { [weak self] pick in self?.picked(pick) }
        content.onChoosePicture = { [weak self] in self?.choosePicture() }
        content.onChooseCustomColour = { [weak self] in self?.chooseCustomColour() }
        content.onCancel = { [weak self] in self?.close() }
    }

    /// Opens the popover below `anchor` for the icon of a button of `type` in `colour`, and puts the keyboard focus in
    /// the search field, so the person can type, or press Down to enter the grid.
    func show(icon: TouchbaraCore.ButtonIcon, type: ButtonType, colour: HexColor?, below anchor: NSView) {
        content.load(icon: icon, kinds: IconPopoverRules.kinds(for: type), colour: colour)
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        content.focusSearch()
    }

    /// Closes the popover without a choice, as Escape and the sheet closing do. Closing a closed popover does nothing.
    func close() {
        popover.performClose(nil)
    }

    /// A pick goes on to the sheet. An icon closes the popover first, and a colour keeps it open.
    private func picked(_ pick: IconPick) {
        if case .icon = pick {
            close()
        }
        onPick?(pick)
    }

    /// Picture… closes the popover, and the sheet opens the picture panel.
    private func choosePicture() {
        close()
        onChoosePicture?()
    }

    /// Custom… closes the popover, and the sheet opens the colour panel, which is not part of the popover.
    private func chooseCustomColour() {
        close()
        onChooseCustomColour?()
    }
}
