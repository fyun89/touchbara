import AppKit
import IOSurface
import TouchbaraCore

/// The bar in App Touch Bar mode: the mirror picture, a message in its place when there is no picture, and a native
/// button at the right end that returns to the function keys.
final class MirrorBarView: NSView {
    /// The picture. The coordinator connects its touches to the mirror service.
    let picture = MirrorView()
    /// Returns to the function keys.
    var onSwitch: (() -> Void)?
    /// Opens the Screen Recording pane in System Settings.
    var onOpenScreenRecording: (() -> Void)?

    private let message = StatusMessageView()
    private let switchButton: BarButton

    init(switchTitle: String, switchSymbol: NSImage?) {
        switchButton = BarButton(title: switchTitle, symbol: switchSymbol)
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = BarTheme.background.cgColor
        switchButton.onPress = { [weak self] in self?.onSwitch?() }
        message.onButton = { [weak self] in self?.onOpenScreenRecording?() }
        addSubview(picture)
        addSubview(message)
        addSubview(switchButton)
    }

    required init?(coder: NSCoder) {
        fatalError("MirrorBarView is created in code only")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func layout() {
        super.layout()
        let switchWidth = BarTheme.mirrorSwitchWidth
        let gap = BarTheme.itemInset
        let inset = BarMargins.edgeInset
        switchButton.frame = NSRect(
            x: bounds.width - switchWidth - inset, y: gap, width: switchWidth,
            height: bounds.height - 2 * gap)
        let area = NSRect(
            x: inset, y: 0, width: max(0, bounds.width - switchWidth - 2 * inset - gap),
            height: bounds.height)
        picture.frame = area
        message.frame = area
    }

    /// Shows a frame from the picture stream.
    func show(_ surface: IOSurfaceRef) {
        picture.isHidden = false
        message.isHidden = true
        picture.show(surface)
    }

    /// Shows the picture area or the message that explains why there is no picture.
    func apply(_ state: MirrorService.State) {
        switch state {
        case .live, .waitingForPicture:
            picture.isHidden = false
            message.isHidden = true
        case .needsScreenRecording:
            showMessage("Allow Screen Recording, then relaunch Touchbara", buttonTitle: "Open Settings")
        case .noPicture:
            showMessage("No Touch Bar picture", buttonTitle: nil)
        case .unavailable(let reason):
            showMessage(reason, buttonTitle: nil)
        case .off:
            showMessage("The Touch Bar mirror is off", buttonTitle: nil)
        }
    }

    private func showMessage(_ text: String, buttonTitle: String?) {
        picture.isHidden = true
        message.isHidden = false
        message.show(text: text, buttonTitle: buttonTitle)
    }
}
