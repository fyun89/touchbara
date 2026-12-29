import AppKit
import CoreGraphics
import Foundation
import TouchbaraCore

/// The sizes of the group picker's tiles and of the row they make. Pure arithmetic on the theme's font and
/// spacing and on the entries, so the picker's size is known before any window exists.
enum BarGroupPickerMetrics {
    /// The height of every tile, whatever its name, so the row is one even band.
    static let tileHeight: CGFloat = 30
    /// The room a tile keeps on each side of its icon and its name.
    static let tileContentMargin: CGFloat = 10
    /// The side of a tile's icon: the symbol's point size with the room the theme keeps around a symbol.
    static let iconSide: CGFloat = BarTheme.symbolPointSize + BarTheme.symbolFrameInset

    /// The x where a tile's name starts: after the margin, and after the icon and its gap when there is an icon.
    static func nameOriginX(hasIcon: Bool) -> CGFloat {
        tileContentMargin + (hasIcon ? iconSide + BarTheme.symbolGap : 0)
    }

    /// The size of the tile for `entry`. With its name: the room before the name, the whole name rounded up to a
    /// whole point so that it is never cut, and the margin after it. Without its name: the icon between two margins,
    /// so that every icon-only tile is the same width whatever its name.
    static func tileSize(for entry: GroupPickerEntry, showsName: Bool = true) -> CGSize {
        guard showsName else {
            return CGSize(width: 2 * tileContentMargin + iconSide, height: tileHeight)
        }
        let hasIcon = SymbolImage.firstKnownName(in: entry.symbolCandidates) != nil
        let nameWidth = (entry.title as NSString).size(withAttributes: [.font: BarTheme.titleFont]).width
        let width = nameOriginX(hasIcon: hasIcon) + ceil(nameWidth) + tileContentMargin
        return CGSize(width: width, height: tileHeight)
    }

    /// The size of the whole picker: one row of tiles with the theme's spacing between them, inside the popup's
    /// padding on every side. `showsNames` false sizes every tile to its icon.
    static func panelSize(for entries: [GroupPickerEntry], showsNames: Bool = true) -> CGSize {
        let tiles = entries.reduce(CGFloat(0)) { total, entry in
            total + tileSize(for: entry, showsName: showsNames).width
        }
        let gaps = BarTheme.itemSpacing * CGFloat(max(entries.count - 1, 0))
        let padding = 2 * BarTheme.popupPadding
        return CGSize(width: tiles + gaps + padding, height: tileHeight + padding)
    }

    /// Whether the tiles of `entries` keep their names in `display`, the bar's display: they do when the row with names
    /// is no wider than the display on the screen at `scale`. The row is measured in design points, so the display's
    /// width is taken over the scale. When it is wider, every tile drops its name, as the tab strip does.
    static func namesFit(_ entries: [GroupPickerEntry], in display: CGRect, scale: BarScale) -> Bool {
        GroupPickerScale.namesFit(
            designRowWidth: panelSize(for: entries).width, displayWidth: display.width, scale: scale)
    }
}

/// The one-row group picker of the bar. It opens from the bar's switch button with one tile per group, the current
/// group's tile blue and the others grey, and it reports through the two closures it was opened with: the group of a
/// tile the user clicked, or a dismissal (Esc, a press anywhere else, or five seconds without input). It never
/// activates the app and is never key. A session calls at most one closure, exactly once; `close()` and a replacing
/// `open` call none. Esc from another app reaches the picker only with the Accessibility grant, because macOS gives a
/// global monitor the key presses of other apps only then. Main thread only.
final class BarGroupPickerPanel {
    /// How a session ended: a tile was chosen, the picker was dismissed, or it was closed without a word.
    private enum Outcome {
        case chose(GroupID)
        case dismissed
        case closed
    }

    /// The picker's window: borderless and non-activating, never key and never main, so it takes no keystrokes.
    /// It takes mouse events, so a tile can be clicked, and pointer movement, so the idle rule sees the pointer.
    /// Its level is the Dock's own, one above the bar, so it draws over the bar.
    private final class Window: NSPanel {
        override var canBecomeKey: Bool { false }

        override var canBecomeMain: Bool { false }

        /// A window that holds `content` as its content view, ready to be placed and shown.
        static func make(content: NSView) -> Window {
            let window = Window(
                contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false)
            window.isFloatingPanel = true
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)))
            window.collectionBehavior = [.canJoinAllSpaces, .stationary]
            window.hidesOnDeactivate = false
            window.isReleasedWhenClosed = false
            window.ignoresMouseEvents = false
            window.acceptsMouseMovedEvents = true
            window.hasShadow = false
            window.isOpaque = false
            window.backgroundColor = .clear
            window.appearance = NSAppearance(named: .darkAqua)
            window.contentView = content
            return window
        }
    }

    /// One group's tile: its icon and, when the row has room for names, its whole name on a rounded fill. Blue for
    /// the group the bar shows now and grey for the others. A press and release on the tile report its group.
    /// VoiceOver reads it as a button named after the group, and can press it. Main thread only.
    private final class Tile: NSView {
        /// The group this tile switches to.
        private let group: GroupID
        /// The group's name, in full.
        private let title: String
        /// Whether this tile is the group the bar shows now.
        private let isCurrent: Bool
        /// Whether the tile draws its name. When it does not, the tile is icon only and its name is its tooltip.
        private let showsName: Bool
        /// What the tile does with its group when it is clicked.
        private let choose: (GroupID) -> Void
        /// The x where the name starts, after the margin and after the icon when there is one.
        private let nameOriginX: CGFloat

        init(entry: GroupPickerEntry, showsName: Bool, choose: @escaping (GroupID) -> Void) {
            group = entry.id
            title = entry.title
            isCurrent = entry.isCurrent
            self.showsName = showsName
            self.choose = choose
            let icon = SymbolImage.make(
                named: SymbolImage.firstKnownName(in: entry.symbolCandidates), description: entry.title)
            nameOriginX = BarGroupPickerMetrics.nameOriginX(hasIcon: icon != nil)
            let size = BarGroupPickerMetrics.tileSize(for: entry, showsName: showsName)
            super.init(frame: NSRect(origin: .zero, size: size))
            wantsLayer = true
            layer?.cornerRadius = BarTheme.buttonCornerRadius
            layer?.backgroundColor = (isCurrent ? BarTheme.toggleOnFill : BarTheme.buttonFill).cgColor
            if let icon {
                addSubview(makeIcon(icon))
            }
            setUpAccessibility()
            updateTrackingAreas()
        }

        required init?(coder: NSCoder) {
            fatalError("A picker's tile is built in code only")
        }

        /// Draws the whole name in the title font when the tile shows it. The tile is measured to hold
        /// the name, so nothing is cut.
        override func draw(_ dirtyRect: NSRect) {
            guard showsName else { return }
            let attributes: [NSAttributedString.Key: Any] = [
                .font: BarTheme.titleFont, .foregroundColor: BarTheme.foreground
            ]
            let text = title as NSString
            let textHeight = text.size(withAttributes: attributes).height
            let origin = NSPoint(x: nameOriginX, y: (bounds.height - textHeight) / 2)
            text.draw(at: origin, withAttributes: attributes)
        }

        /// The icon at the left of the tile, centred across its height and tinted the bar's ink.
        private func makeIcon(_ image: NSImage) -> NSImageView {
            let side = BarGroupPickerMetrics.iconSide
            let margin = BarGroupPickerMetrics.tileContentMargin
            let frame = NSRect(x: margin, y: (bounds.height - side) / 2, width: side, height: side)
            let icon = NSImageView(frame: frame)
            icon.image = image
            icon.contentTintColor = BarTheme.foreground
            return icon
        }

        /// What VoiceOver reads: a button named after the group, selected when it is the group the bar shows now,
        /// since the blue fill alone says nothing to a voice. The icon is not read on its own.
        private func setUpAccessibility() {
            setAccessibilityElement(true)
            setAccessibilityRole(.button)
            setAccessibilityLabel(title)
            setAccessibilitySelected(isCurrent)
            setAccessibilityChildren([])
            if isCurrent {
                setAccessibilityHelp("The group the bar shows now")
            }
        }

        /// Keeps the tracking area in step with the tile. Only an icon-only tile has one, since its name is then its
        /// tooltip. The area is active while this app is inactive too, which lets the hover reach a window that is
        /// never key.
        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            for area in Array(trackingAreas) {
                removeTrackingArea(area)
            }
            guard !showsName else { return }
            let options: NSTrackingArea.Options = [.activeAlways, .mouseEnteredAndExited, .inVisibleRect]
            addTrackingArea(NSTrackingArea(rect: bounds, options: options, owner: self, userInfo: nil))
        }

        /// Schedules the full name as the tooltip once the pointer rests on the tile. The bar's own tooltip shows it,
        /// since AppKit's `toolTip` does not show while this app is inactive, which is nearly always.
        override func mouseEntered(with event: NSEvent) {
            super.mouseEntered(with: event)
            BarTooltip.shared.schedule(text: title, for: self)
        }

        /// Takes the tooltip down when the pointer leaves the tile.
        override func mouseExited(with event: NSEvent) {
            super.mouseExited(with: event)
            BarTooltip.shared.hide()
        }

        /// The one action the tile offers is press, so VoiceOver can choose the group as a click does.
        override func accessibilityActionNames() -> [NSAccessibility.Action] {
            [.press]
        }

        /// Chooses the group when VoiceOver presses the tile. The tile lists no other action.
        override func accessibilityPerformAction(_ action: NSAccessibility.Action) {
            guard action == .press else { return }
            choose(group)
        }

        /// The tile answers the first click, even though the picker is not key.
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        /// The whole tile takes the press, the icon included. The icon is a control that would keep the press for
        /// itself, and then the release would never reach this tile.
        override func hitTest(_ point: NSPoint) -> NSView? {
            frame.contains(point) ? self : nil
        }

        /// Takes the press, so that the release which ends the click comes to this tile.
        override func mouseDown(with event: NSEvent) {}

        /// Reports the group when the click ends inside the tile, and nothing when it ends outside.
        override func mouseUp(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            guard bounds.contains(point) else { return }
            choose(group)
        }
    }

    /// The picker's ground: a dark rounded rectangle with the popup's padding on every side, holding one row of
    /// tiles in the entries' order. The window around it is clear, so the rounded corners show. VoiceOver reads the
    /// row as a group named "Groups". Main thread only.
    private final class Content: NSView {
        /// The tiles of the open picker, in row order.
        private var tiles: [Tile] = []

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            layer?.backgroundColor = BarTheme.popupBackground.cgColor
            layer?.cornerRadius = BarTheme.buttonCornerRadius
            setAccessibilityElement(true)
            setAccessibilityRole(.group)
            setAccessibilityLabel("Groups")
        }

        required init?(coder: NSCoder) {
            fatalError("A picker's ground is built in code only")
        }

        /// Replaces the row with one tile per entry, in the entries' order, each reporting its group to `choose`.
        /// Every tile shows its name when `showsNames` is true, and only its icon when it is false.
        func apply(entries: [GroupPickerEntry], showsNames: Bool, choose: @escaping (GroupID) -> Void) {
            tiles.forEach { $0.removeFromSuperview() }
            tiles = entries.map { Tile(entry: $0, showsName: showsNames, choose: choose) }
            var tileX = BarTheme.popupPadding
            for tile in tiles {
                tile.setFrameOrigin(NSPoint(x: tileX, y: BarTheme.popupPadding))
                addSubview(tile)
                tileX += tile.frame.width + BarTheme.itemSpacing
            }
        }
    }

    /// The events the local monitor watches: the keys and presses that can end a session, and the moving pointer.
    private static let localEvents: NSEvent.EventTypeMask = [
        .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .mouseMoved
    ]
    /// The events the global monitor watches: the keys and presses of other apps.
    private static let globalEvents: NSEvent.EventTypeMask = [
        .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown
    ]
    /// The key code of Esc.
    private static let escapeKeyCode: UInt16 = 53
    /// How often the idle rule is checked. The rule itself is Core's `GroupPicker.hasExpired`.
    private static let idleTick: TimeInterval = 0.25

    private let clock: () -> TimeInterval
    private let panel: Window
    private let content: Content
    /// The window's content view. It holds the ground directly at full size, and a scale host below full size.
    private let container: NSView
    /// The design size the ground is hosted at, or nil while the ground is the container's content itself.
    private var hostedDesignSize: CGSize?
    /// Whether a session is running: the picker is on the screen with its monitors and its timer installed.
    private(set) var isOpen = false
    private var localMonitor: Any?
    private var globalMonitor: Any?
    private var timer: Timer?
    /// The clock's reading at the last input. The idle rule counts from it.
    private var lastInput: TimeInterval = 0
    private var onChoose: ((GroupID) -> Void)?
    private var onDismiss: (() -> Void)?

    /// Builds a picker that reads the time from `clock`. The default is the system's uptime, which is what a real
    /// picker counts with, and a test can pass a clock that it moves itself.
    init(clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.clock = clock
        let ground = Content()
        let holder = NSView()
        holder.addSubview(ground)
        content = ground
        container = holder
        panel = Window.make(content: holder)
    }

    /// Shows the picker with one tile per entry, beside `anchor`, the switch button's rectangle, kept inside `display`,
    /// the bar display's frame. Both are in top-left global coordinates. Every tile shows its name when the row with
    /// names fits `display`, and only its icon when it does not. `onChoose` gets the group of the tile the user clicks
    /// or presses, and `onDismiss` gets every other way of ending the session. Returns false and shows nothing when
    /// `entries` is empty. An open picker is replaced without any callback.
    /// `scale` is the scale the bar is drawn at: the picker is drawn at it, and its names fit `display` at it.
    @discardableResult
    func open(
        entries: [GroupPickerEntry], anchor: CGRect, display: CGRect, scale: BarScale,
        onChoose: @escaping (GroupID) -> Void, onDismiss: @escaping () -> Void
    ) -> Bool {
        precondition(Thread.isMainThread, "BarGroupPickerPanel is used on the main thread only")
        guard !entries.isEmpty else { return false }
        finish(.closed)
        self.onChoose = onChoose
        self.onDismiss = onDismiss
        isOpen = true
        lastInput = clock()
        let showsNames = BarGroupPickerMetrics.namesFit(entries, in: display, scale: scale)
        content.apply(entries: entries, showsNames: showsNames) { [weak self] group in
            self?.finish(.chose(group))
        }
        let size = BarGroupPickerMetrics.panelSize(for: entries, showsNames: showsNames)
        show(size: size, anchor: anchor, display: display, scale: scale)
        startIdleTimer()
        installMonitors()
        return true
    }

    /// Closes the picker without calling anything. The bar's controller uses this when fn, Edit Bar, hiding the bar
    /// or a rebuild takes the picker away. It goes because something else took over, not because the user answered.
    func close() {
        precondition(Thread.isMainThread, "BarGroupPickerPanel is used on the main thread only")
        finish(.closed)
    }

    /// Takes the monitors and the timer down and takes the window and any tooltip off the screen, so a picker that is
    /// let go of leaves nothing watching events or the clock, and nothing on the screen, behind. It calls no closure.
    deinit {
        removeMonitors()
        timer?.invalidate()
        BarTooltip.shared.hide()
        panel.orderOut(nil)
    }

    /// Sizes the window to the row, places it beside the switch button and shows it without activating the app.
    /// The row lays out at `size` in design points and is drawn at `scale`, so the frame is the size on the screen.
    private func show(size: CGSize, anchor: CGRect, display: CGRect, scale: BarScale) {
        let layout = GroupPickerScale.layout(
            designSize: size, anchor: anchor, display: display, designGap: BarTheme.popupGap, scale: scale)
        install(designSize: scale == .full ? nil : layout.hostDesignSize)
        panel.setFrame(BarGeometry.appKitFrame(for: layout.frame), display: true)
        relayout(size: layout.frame.size)
        panel.orderFrontRegardless()
    }

    /// Puts the ground in the container: the ground itself at full size, and below full size a scale host that lays
    /// it out at `designSize`. The host is made again only when the design size changes.
    private func install(designSize: CGSize?) {
        guard designSize != hostedDesignSize else { return }
        content.removeFromSuperview()
        container.subviews.forEach { $0.removeFromSuperview() }
        if let designSize {
            container.addSubview(BarScaleView(content: content, designSize: designSize))
        } else {
            container.addSubview(content)
        }
        hostedDesignSize = designSize
    }

    /// Sizes what the container holds to the picker's size on the screen. A hosted ground is laid out by its host at
    /// once, and an unhosted ground has its bounds reset to its frame.
    private func relayout(size: CGSize) {
        guard let inner = container.subviews.first else { return }
        inner.frame = NSRect(origin: .zero, size: size)
        if hostedDesignSize == nil {
            content.bounds = NSRect(origin: .zero, size: size)
        }
        inner.layoutSubtreeIfNeeded()
    }

    /// Installs the local monitor, which sees the events this app is handed, and the global monitor, which sees the
    /// events other apps are handed. Both hold the picker weakly and both come down with the session.
    private func installMonitors() {
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: Self.localEvents) { [weak self] event in
            guard let self else { return event }
            return self.handleLocal(event)
        }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: Self.globalEvents) { [weak self] event in
            self?.handleGlobal(event)
        }
    }

    /// What an event of this app does, and the event to hand on. Esc ends the picker and is swallowed, so nothing
    /// behind it hears it. A press outside the picker ends it and is handed on untouched, so the click still reaches
    /// what the pointer hit. A press on the picker is left to its tile. Any other event only keeps the picker alive.
    private func handleLocal(_ event: NSEvent) -> NSEvent? {
        if event.type == .keyDown && event.keyCode == Self.escapeKeyCode {
            finish(.dismissed)
            return nil
        }
        if Self.isPress(event) && event.window !== panel {
            finish(.dismissed)
        } else {
            lastInput = clock()
        }
        return event
    }

    /// What an event of another app does: Esc ends the picker, and so does any press. No other key does.
    private func handleGlobal(_ event: NSEvent) {
        if event.type == .keyDown && event.keyCode != Self.escapeKeyCode {
            return
        }
        finish(.dismissed)
    }

    /// Whether `event` is a press of any mouse button.
    private static func isPress(_ event: NSEvent) -> Bool {
        [NSEvent.EventType.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type)
    }

    /// Starts the repeated check of the idle rule, on the picker's own clock.
    private func startIdleTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: Self.idleTick, repeats: true) { [weak self] _ in
            self?.checkIdle()
        }
    }

    /// Dismisses the picker once the idle rule says it has had no input for long enough.
    private func checkIdle() {
        guard GroupPicker.hasExpired(lastInput: lastInput, now: clock()) else { return }
        finish(.dismissed)
    }

    /// Ends the open session, and only that one: the monitors and the timer come down, the window and any tooltip of a
    /// tile leave the screen and the picker is marked closed. Only then does one closure run. The closures are taken
    /// out first, so a second trigger, or an `open` from inside a callback, cannot report twice.
    private func finish(_ outcome: Outcome) {
        guard isOpen else { return }
        let choose = onChoose
        let dismiss = onDismiss
        onChoose = nil
        onDismiss = nil
        isOpen = false
        removeMonitors()
        timer?.invalidate()
        timer = nil
        BarTooltip.shared.hide()
        panel.orderOut(nil)
        switch outcome {
        case .chose(let group):
            choose?(group)
        case .dismissed:
            dismiss?()
        case .closed:
            break
        }
    }

    /// Takes both monitors down and forgets them, so that no monitor outlives the session that installed it.
    private func removeMonitors() {
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        localMonitor = nil
        globalMonitor = nil
    }
}
