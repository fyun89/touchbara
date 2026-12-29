import AppKit
import TouchbaraCore

/// Shows the inventory popup above the bar, or below the bar when the screen has no room above it, and the group tab
/// strip between the bar and the popup. The popup is as wide as the bar and moves with it. The strip shows from two
/// groups on, and then the popup sits further from the bar by the strip's height. The strip follows `isShown`: it shows
/// with the popup, hides with it, and `place` never shows it while the popup is hidden. The popup is drawn at the
/// bar's scale: its view lays out at the design size, and a scale host draws it smaller on a narrow display.
/// Main thread only.
final class EditPopupController {
    private let panel: EditPopupPanel
    private let view: EditPopupView
    /// The panel's content view. It holds the popup's view at full size, and a scale host below full size.
    private let container: NSView
    /// The group tabs between the bar and the popup. This controller owns the strip, which follows `isShown`: it shows
    /// with the popup, hides with it, and `place` never shows it while the popup is hidden.
    private let tabs = EditGroupTabsPanel()
    /// The bar's natural height from the config. The popup's natural height is this plus its own rows.
    private let barHeight: CGFloat
    /// Where a tab press goes: edit mode, which shows the group. Held weakly, as the popup holds it.
    private weak var commands: EditCommands?
    /// What the popup last showed, which gives the tabs their groups, the group being edited and the look of the bar.
    private var model: EditPopupModel?
    /// The bar's row and display at the last placement, so that the popup and the strip follow a change of the model.
    private var row: CGRect?
    private var display: CGRect?
    /// The scale the popup is drawn at, as the last placement gave it.
    private var scale = BarScale.full
    /// The design size the view is hosted at, or nil while the view is the container's content itself.
    private var hostedDesignSize: CGSize?
    /// Whether the popup sits below the bar at the last placement, which is where the strip hangs from.
    private var isBelowBar = false
    /// Whether the popup is on screen: `show` sets it before it places, so the placement orders the strip in with the
    /// popup, and `hide` clears it.
    private var isShown = false

    init(commands: EditCommands, editor: EditBarDelegate, context: BarItemContext, barHeight: CGFloat) {
        self.barHeight = barHeight
        self.commands = commands
        panel = EditPopupPanel.make(commands: commands)
        view = EditPopupView(commands: commands, editor: editor, context: context, barHeight: barHeight)
        container = NSView()
        container.addSubview(view)
        panel.contentView = container
    }

    /// Shows the popup beside the bar's row, with the strip shown with it. It takes key by default, so that Esc
    /// reaches edit mode; the bar coming back passes `takesKey: false`, which puts the popup in front and leaves the
    /// keyboard where it was. `display` is the bar's display, and `scale` is the scale the bar is drawn at.
    func show(model: EditPopupModel, row: CGRect, display: CGRect, scale: BarScale, takesKey: Bool = true) {
        update(model)
        isShown = true
        place(row: row, display: display, scale: scale)
        if takesKey {
            panel.makeKeyAndOrderFront(nil)
        } else {
            panel.orderFront(nil)
        }
    }

    /// Shows the newest state of edit mode: the popup's content, and the tabs and the popup's place for its groups.
    func update(_ model: EditPopupModel) {
        view.apply(model)
        self.model = model
        guard isShown, let row, let display else { return }
        place(row: row, display: display, scale: scale)
    }

    /// Moves the popup with the bar's row, given in top-left global coordinates like the row itself. `display` is the
    /// bar's display: the popup goes above the row when that display has room for it there, and below the row when it
    /// does not (`EditPopupPlacement`). `scale` is the scale the bar is drawn at, and the popup, its gap and the strip
    /// all take it. The strip is ordered in only while the popup is on screen, so a placement that runs while the
    /// popup is hidden moves the hidden popup and leaves the strip hidden.
    func place(row: CGRect, display: CGRect, scale: BarScale) {
        self.row = row
        self.display = display
        self.scale = scale
        let entries = tabEntries
        let sizes = EditPopupScale.Sizes(
            barNaturalHeight: barHeight, chromeHeight: BarTheme.popupChromeHeight,
            popupGap: BarTheme.popupGap)
        let layout = EditPopupScale.layout(
            row: row, display: display, sizes: sizes,
            stripShown: GroupTabs.isShown(groupCount: entries.count),
            scale: scale)
        view.setBarHeight(layout.tileRowDesignHeight)
        isBelowBar = layout.isBelowBar
        installContent(designSize: scale == .full ? nil : layout.hostDesignSize)
        let frame = BarGeometry.appKitFrame(for: layout.frame)
        if panel.frame != frame {
            panel.setFrame(frame, display: true)
        }
        relayout(size: layout.frame.size)
        // The strip belongs to the popup, so a placement while the popup is hidden orders nothing in. The bar's tick
        // calls this every 0.2 s while edit mode is on, also while the bar is hidden, and a hidden bar keeps its strip
        // hidden until the bar and the popup come back.
        guard isShown else { return }
        showTabs(entries, row: row)
    }

    /// Takes the popup off the screen, and its strip with it.
    func hide() {
        isShown = false
        tabs.hide()
        panel.tabGroups = []
        panel.orderOut(nil)
    }

    /// Makes the popup the key window again, so the keyboard goes back to it and Esc, Save and the name
    /// edit work without a click. A quit uses this after Keep Editing, once its alert has closed. Nothing
    /// happens while the popup is hidden, since a hidden popup has nothing to type into.
    func returnKey() {
        guard isShown else { return }
        panel.makeKeyAndOrderFront(nil)
    }

    /// Puts the popup's view in the container: the view itself at full size, and below full size a scale host that lays
    /// it out at `designSize`. The host is made again only when the design size changes.
    private func installContent(designSize: CGSize?) {
        guard designSize != hostedDesignSize else { return }
        view.removeFromSuperview()
        container.subviews.forEach { $0.removeFromSuperview() }
        if let designSize {
            container.addSubview(BarScaleView(content: view, designSize: designSize))
        } else {
            container.addSubview(view)
        }
        hostedDesignSize = designSize
    }

    /// Sizes what the container holds to the popup's size on the screen, then lays the popup's rows out. A host
    /// lays its view out at its design size at once. An unhosted view has its bounds reset to its frame.
    private func relayout(size: CGSize) {
        guard let inner = container.subviews.first else { return }
        inner.frame = NSRect(origin: .zero, size: size)
        if hostedDesignSize == nil {
            view.bounds = NSRect(origin: .zero, size: size)
        }
        inner.layoutSubtreeIfNeeded()
    }

    /// One tab for each group of the model, in config order, with the group being edited marked.
    private var tabEntries: [GroupPickerEntry] {
        guard let model else { return [] }
        return GroupPicker.entries(groups: model.groups, current: model.layer)
    }

    /// Shows the strip for `entries` on the bar's row, hanging from the bottom edge when the popup is below the bar.
    /// Fewer than two groups show no strip, and the popup then keeps its place.
    private func showTabs(_ entries: [GroupPickerEntry], row: CGRect) {
        guard let appearance = model?.appearance, GroupTabs.isShown(groupCount: entries.count) else {
            panel.tabGroups = []
            tabs.hide()
            return
        }
        panel.tabGroups = entries.map(\.id)
        tabs.show(
            tabs: entries, row: row, belowBar: isBelowBar,
            ground: EditGroupTabsPanel.groundFill(for: appearance, mode: GlassSupport.mode(for: appearance)),
            scale: scale, accessibleNames: model?.tabNames ?? [:],
            appIconBundleIDs: model?.appIconBundleIDs ?? [:],
            onChoose: { [weak self] group in self?.commands?.showGroup(group) })
    }
}
