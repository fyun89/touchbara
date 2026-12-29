import AppKit
import CoreGraphics
import TouchbaraCore

/// The strip of group tabs the Edit Bar draws on the top edge of the bar, between the bar and the popup, or on the
/// bottom edge when the popup is below the bar. One folder tab per group. The tab of the group being edited takes the
/// bar's ground, so it joins the bar, and the others take the button fill. Names drop to icons when they would take
/// more than half the bar (`GroupTabs.layout`). The strip never becomes key, so the popup keeps the keyboard. A press
/// on a tab reports its group through the closure `show` was given, and nothing else. Main thread only.
final class EditGroupTabsPanel {
    /// The strip's window: borderless and non-activating, never key and never main, so it takes no keystrokes. It
    /// sits at the bar's level, as the popup does, so the Dock draws over it the same way.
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
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) - 1)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary]
            window.hidesOnDeactivate = false
            window.isReleasedWhenClosed = false
            window.hasShadow = false
            window.isOpaque = false
            window.backgroundColor = .clear
            window.appearance = NSAppearance(named: .darkAqua)
            window.contentView = content
            return window
        }
    }

    /// The window's content: the tabs and nothing else. A point on a tab reaches that tab, and a point on the strip
    /// between two tabs reaches no view. Main thread only.
    private final class Strip: NSView {
        /// The tabs on the strip, from left to right.
        private var tabs: [Tab] = []

        init() {
            super.init(frame: .zero)
            setAccessibilityElement(true)
            setAccessibilityRole(.tabGroup)
            setAccessibilityLabel("Groups")
        }

        required init?(coder: NSCoder) {
            fatalError("The group tabs' strip is built in code only")
        }

        /// Replaces the tabs with `newTabs`, in their order, and makes them the strip's accessible children.
        func setTabs(_ newTabs: [Tab]) {
            tabs.forEach { $0.removeFromSuperview() }
            tabs = newTabs
            for tab in tabs {
                addSubview(tab)
            }
            setAccessibilityChildren(tabs)
        }

        /// The tab under a point, or nothing where the point is on the strip but on no tab.
        override func hitTest(_ point: NSPoint) -> NSView? {
            let hit = super.hitTest(point)
            return hit === self ? nil : hit
        }
    }

    /// One folder tab: its icon and, when the strip has room for it, its name. The corners away from the bar are
    /// rounded and the two corners at the bar are square, so the tab hangs from the bar's top edge, or from its bottom
    /// edge when the strip is below the bar. A press and release inside the tab report its group. VoiceOver reads a
    /// tab as a radio button with the tab subrole, named after the whole group name, and selected when it is the group
    /// being edited. When the tab shows less than the whole name, its tooltip gives the whole name. Main thread only.
    private final class Tab: NSView {
        /// The group this tab switches to.
        private let group: GroupID
        /// The group's name in full: the accessible name, and the tooltip when the tab shows less of it.
        private let name: String
        /// The text the tab draws: the name as `GroupTabs.title(for:)` cuts it, or nil for an icon-only tab.
        private let text: String?
        /// Whether the tab shows less than the whole name, so that its tooltip gives the whole name.
        private let hidesPartOfName: Bool
        /// Whether this tab is the group being edited. It takes the bar's ground and the foreground ink.
        private let isSelected: Bool
        /// What a press on the tab reports.
        private let onChoose: (GroupID) -> Void

        /// The x where the name starts: the padding, the icon and the gap after the icon.
        private static let textOriginX = GroupTabs.padding + GroupTabs.iconWidth + GroupTabs.nameGap

        /// The colour of the icon and the text: the bar's foreground on the selected tab, the popup's text on the rest.
        private var ink: NSColor {
            isSelected ? BarTheme.foreground : BarTheme.popupText
        }

        init(
            entry: GroupPickerEntry, frame: NSRect, showsName: Bool, belowBar: Bool, ground: NSColor,
            accessibleName: String, appBundleID: String?, onChoose: @escaping (GroupID) -> Void
        ) {
            let shown = showsName ? GroupTabs.title(for: entry.title) : nil
            group = entry.id
            name = accessibleName
            text = shown
            hidesPartOfName = shown != entry.title
            isSelected = entry.isCurrent
            self.onChoose = onChoose
            super.init(frame: frame)
            wantsLayer = true
            layer?.backgroundColor = (isSelected ? ground : BarTheme.buttonFill).cgColor
            layer?.cornerRadius = BarTheme.buttonCornerRadius
            layer?.maskedCorners = Tab.roundedCorners(belowBar: belowBar)
            addIcon(for: entry, appBundleID: appBundleID)
            setUpAccessibility()
            updateTrackingAreas()
        }

        required init?(coder: NSCoder) {
            fatalError("A group tab is built in code only")
        }

        /// Draws the name, cut as `GroupTabs.title(for:)` gives it, in the popup's message font.
        override func draw(_ dirtyRect: NSRect) {
            guard let text else { return }
            let attributes: [NSAttributedString.Key: Any] = [
                .font: BarTheme.popupMessageFont, .foregroundColor: ink
            ]
            let string = text as NSString
            let textHeight = string.size(withAttributes: attributes).height
            let origin = NSPoint(x: Tab.textOriginX, y: (bounds.height - textHeight) / 2)
            string.draw(at: origin, withAttributes: attributes)
        }

        /// Adds the icon at the left of the tab, centred across its height: the app's icon on the app tab, otherwise a
        /// template symbol in the tab's ink.
        private func addIcon(for entry: GroupPickerEntry, appBundleID: String?) {
            guard let image = Tab.icon(for: entry, appBundleID: appBundleID) else { return }
            let side = GroupTabs.iconWidth
            let origin = NSPoint(x: GroupTabs.padding, y: (bounds.height - side) / 2)
            let view = NSImageView(frame: NSRect(origin: origin, size: NSSize(width: side, height: side)))
            view.image = image
            view.contentTintColor = ink
            addSubview(view)
        }

        /// The app's own icon when `appBundleID` names an app the system finds, at the tab's icon width, in the app's
        /// colours and not as a template. Otherwise the first icon name the system knows, as a 12 pt template symbol.
        /// `SymbolImage.make` sizes its symbols for the bar, so the tab sizes its own.
        private static func icon(for entry: GroupPickerEntry, appBundleID: String?) -> NSImage? {
            let side = GroupTabs.iconWidth
            if let appBundleID, let appIcon = ButtonItemFactory.appIcon(bundleID: appBundleID, size: side) {
                return appIcon
            }
            guard let name = SymbolImage.firstKnownName(in: entry.symbolCandidates),
                let image = NSImage(systemSymbolName: name, accessibilityDescription: entry.title)
            else {
                return nil
            }
            let configuration = NSImage.SymbolConfiguration(
                pointSize: GroupTabs.iconWidth, weight: .medium)
            let sized = image.withSymbolConfiguration(configuration) ?? image
            sized.isTemplate = true
            return sized
        }

        /// The corners the tab rounds: the top pair above the bar, and the bottom pair below it. Those are the corners
        /// away from the bar, so the two corners at the bar stay square and meet it.
        private static func roundedCorners(belowBar: Bool) -> CACornerMask {
            if belowBar {
                return [.layerMinXMinYCorner, .layerMaxXMinYCorner]
            }
            return [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        }

        /// What VoiceOver reads: a radio button with the tab subrole, named after the whole group, and selected when it
        /// is the group being edited, since the fill alone says nothing to a voice. The icon is not read on its own.
        private func setUpAccessibility() {
            setAccessibilityElement(true)
            setAccessibilityRole(.radioButton)
            setAccessibilitySubrole(.tabButtonSubrole)
            setAccessibilityLabel(name)
            setAccessibilitySelected(isSelected)
            setAccessibilityChildren([])
        }

        /// Keeps the tooltip's tracking area in step with the tab. Only a tab that shows less of its name has one.
        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            for area in Array(trackingAreas) {
                removeTrackingArea(area)
            }
            guard hidesPartOfName else { return }
            let options: NSTrackingArea.Options = [.activeAlways, .mouseEnteredAndExited, .inVisibleRect]
            addTrackingArea(NSTrackingArea(rect: bounds, options: options, owner: self, userInfo: nil))
        }

        /// Schedules the whole name as the tooltip once the pointer rests on the tab. The bar's own tooltip shows it,
        /// since AppKit's `toolTip` does not show while this app is inactive, which is nearly always. Unlike the bar's
        /// buttons, the name still shows while the bar is edited, since the strip is not under the items' overlays.
        override func mouseEntered(with event: NSEvent) {
            super.mouseEntered(with: event)
            BarTooltip.shared.schedule(text: name, for: self, evenWhileSuppressed: true)
        }

        /// Takes the tooltip down when the pointer leaves the tab.
        override func mouseExited(with event: NSEvent) {
            super.mouseExited(with: event)
            BarTooltip.shared.hide()
        }

        /// The one action a tab offers is press, so VoiceOver can choose its group as a click does.
        override func accessibilityActionNames() -> [NSAccessibility.Action] {
            [.press]
        }

        /// Chooses the group when VoiceOver presses the tab.
        override func accessibilityPerformAction(_ action: NSAccessibility.Action) {
            guard action == .press else { return }
            onChoose(group)
        }

        /// The tab answers the first click, even though the strip is not key.
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        /// The whole tab takes the press, the icon included, so that the release which ends the click comes here.
        override func hitTest(_ point: NSPoint) -> NSView? {
            frame.contains(point) ? self : nil
        }

        /// Takes the press, so that the release which ends the click comes to this tab. The press hides the
        /// tooltip, as a press on a bar button does.
        override func mouseDown(with event: NSEvent) {
            BarTooltip.shared.hide()
        }

        /// Reports the group when the click ends inside the tab, and nothing when it ends outside.
        override func mouseUp(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            guard bounds.contains(point) else { return }
            onChoose(group)
        }
    }

    /// The strip's content, the container that holds it as the window's content, and the window.
    private let strip: Strip
    private let container: NSView
    private let window: Window
    /// The design size the strip is hosted at, or nil while the strip is the container's content itself.
    private var hostedDesignSize: CGSize?

    /// Builds the strip hidden. Nothing shows until `show` is called.
    init() {
        let content = Strip()
        let holder = NSView()
        holder.addSubview(content)
        strip = content
        container = holder
        window = Window.make(content: holder)
    }

    deinit {
        BarTooltip.shared.hide()
        window.orderOut(nil)
    }

    /// Shows one tab per entry of `tabs`, in their order, on the top edge of `row`, the bar's row in top-left global
    /// coordinates. When `belowBar` is true the strip hangs from the bottom edge of `row` instead, because the popup is
    /// below the bar. The entry marked current is the group being edited, and its tab takes `ground`, the bar's own
    /// fill (see `groundFill`). `scale` is the scale the bar is drawn at, and the strip is drawn at it. A press and
    /// release on a tab call `onChoose` with its group. Fewer than two groups show nothing (`GroupTabs.isShown`).
    /// Showing again moves or rebuilds the strip and calls nothing. The app tab, whose id `appIconBundleIDs` names,
    /// draws the icon of its app.
    func show(
        tabs: [GroupPickerEntry], row: CGRect, belowBar: Bool, ground: NSColor, scale: BarScale,
        accessibleNames: [GroupID: String], appIconBundleIDs: [GroupID: String],
        onChoose: @escaping (GroupID) -> Void
    ) {
        precondition(Thread.isMainThread, "EditGroupTabsPanel is used on the main thread only")
        BarTooltip.shared.hide()
        guard GroupTabs.isShown(groupCount: tabs.count) else {
            hide()
            return
        }
        // GroupTabScale works out the strip's frame, its host size and its tabs at the bar's scale.
        let stripLayout = GroupTabScale.strip(
            ids: tabs.map(\.id), nameWidths: tabs.map(Self.nameWidth(of:)), row: row, belowBar: belowBar,
            scale: scale)
        let views = zip(tabs, stripLayout.tabs).map { entry, tab in
            Tab(
                entry: entry, frame: tab.frame, showsName: tab.showsName, belowBar: belowBar,
                ground: ground, accessibleName: accessibleNames[entry.id] ?? entry.title,
                appBundleID: appIconBundleIDs[entry.id], onChoose: onChoose)
        }
        strip.setTabs(views)
        installStrip(designSize: scale == .full ? nil : stripLayout.hostDesignSize)
        window.setFrame(BarGeometry.appKitFrame(for: stripLayout.frame), display: true)
        relayoutStrip(size: stripLayout.frame.size)
        window.orderFrontRegardless()
    }

    /// Puts the strip in the container: the strip itself at full size, and below full size a scale host that lays
    /// it out at `designSize`. The host is made again only when the design size changes.
    private func installStrip(designSize: CGSize?) {
        guard designSize != hostedDesignSize else { return }
        strip.removeFromSuperview()
        container.subviews.forEach { $0.removeFromSuperview() }
        if let designSize {
            container.addSubview(BarScaleView(content: strip, designSize: designSize))
        } else {
            container.addSubview(strip)
        }
        hostedDesignSize = designSize
    }

    /// Sizes what the container holds to the strip's size on the screen. A hosted strip is laid out by its host at
    /// once, and an unhosted strip has its bounds reset to its frame.
    private func relayoutStrip(size: CGSize) {
        guard let inner = container.subviews.first else { return }
        inner.frame = NSRect(origin: .zero, size: size)
        if hostedDesignSize == nil {
            strip.bounds = NSRect(origin: .zero, size: size)
        }
        inner.layoutSubtreeIfNeeded()
    }

    /// Takes the strip off the screen, and any tooltip of a tab with it.
    func hide() {
        precondition(Thread.isMainThread, "EditGroupTabsPanel is used on the main thread only")
        BarTooltip.shared.hide()
        window.orderOut(nil)
    }

    /// The fill of the selected tab: the colour the bar's ground paints, at the alpha the bar paints it, so the
    /// tab joins the bar. It is `BarGroundView.groundFill`. Glass has no colour there, so a tab beside real glass
    /// takes the flat tint, which only approximates the glass.
    static func groundFill(for appearance: Appearance, mode: GlassMode) -> NSColor {
        return BarGroundView.groundFill(for: appearance, mode: mode)
            ?? BarTheme.color(GroundColour.colour(for: appearance), alpha: BarTheme.flatGlassAlpha)
    }

    /// The width a tab's name takes, measured in the font the tab draws it in and rounded up to a whole point, so that
    /// the name is never cut by a fraction of a point.
    private static func nameWidth(of entry: GroupPickerEntry) -> CGFloat {
        let text = GroupTabs.title(for: entry.title) as NSString
        return ceil(text.size(withAttributes: [.font: BarTheme.popupMessageFont]).width)
    }
}
