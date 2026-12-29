import AppKit
import TouchbaraCore
import TouchbaraSystem

/// One group of the bar: its items placed by Core's `LayoutEngine` in a row of the given width, with the pin button
/// and the group switch of the right-end block after them when the bar has them. The bar builds a new view when the
/// group or the width changes, and only refreshes the controls on each settings tick. With an `editor` the group is in
/// edit mode: each item sits under an overlay, and the group takes drops from the popup and its own items. The switch
/// and the pin are dimmed and inert then, and the countdown line stays hidden. Main thread only.
final class BarLayerView: NSView {
    /// How many items the layout dropped because they did not fit. The switch is never dropped.
    private(set) var droppedCount = 0
    /// Opens the group picker from the switch: called on a hold or a right click on the switch, with the switch's
    /// frame and the frame of the bar's display, both in top-left global coordinates. Nil until the owner sets it.
    var onOpenPicker: ((_ anchor: CGRect, _ display: CGRect) -> Void)?
    private let width: CGFloat
    private let height: CGFloat
    /// The context the views of this layer are built with, fixed for the layer. A change of what the views read (the
    /// words, the More, the presses) comes as a new layer, so no view keeps the context of another view. `reposition`
    /// reuses views only within this layer.
    private let context: BarItemContext
    private let editor: EditBarDelegate?
    /// The group switch as an item, placed after the items. Nil when the bar has no switch.
    private let switchItem: BarItem?
    /// The group switch this layer draws, with the words and the icon names of the group it leads to. Nil
    /// when the bar has no switch.
    private let groupSwitch: GroupSwitch?
    /// The pin button this layer draws, at the right end of a bar that has a group switch. Nil when the bar has
    /// no pin.
    private let pin: BarPin?
    /// The views of each item on this layer by item id.
    private var cells: [String: BarCell] = [:]
    /// The views of the group switch. They are kept apart from `cells`, so that an item with the switch's id cannot
    /// share their key.
    private var switchCell: BarCell?
    /// The views of the pin, kept apart from `cells` and from `switchCell`, since the pin is neither an item nor the
    /// switch. Nil until the layout places the pin for the first time.
    private var pinView: BarButton?
    /// The line under the pin that shows how long is left of the return time. It sits over the pin, so the pin's
    /// views go under it.
    private let countdownLine = CountdownLineView(frame: .zero)
    private let insertionMarker = NSView()
    /// The faint grid slats under the items, which mark every grid unit of the bar in edit mode. Nil when the bar has
    /// no editor.
    private let gridSlats: GridSlatsView?
    /// Whether this layer still owes the slats their fade in. The caller decides, once per edit session: a layer
    /// built with `fadesInGridSlats` false starts as already faded in, shows the slats at their full opacity and
    /// never fades.
    private var didFadeInGridSlats: Bool

    /// Builds one group. `fadesInGridSlats` says whether this layer fades the edit grid in when it first comes
    /// into a window: true for the first edit layer of an edit session, and false for the layers built later in
    /// that session, so a rebuilt bar does not blink the grid in again.
    init(
        items: [BarItem], width: CGFloat, height: CGFloat, context: BarItemContext,
        editor: EditBarDelegate? = nil, groupSwitch: GroupSwitch? = nil, pin: BarPin? = nil,
        fadesInGridSlats: Bool = true
    ) {
        self.width = width
        self.height = height
        self.context = context
        self.editor = editor
        self.groupSwitch = groupSwitch
        self.pin = pin
        self.didFadeInGridSlats = !fadesInGridSlats
        self.switchItem = groupSwitch?.barItem
        gridSlats =
            editor == nil
            ? nil : BarLayerView.makeGridSlats(width: width, height: height, ground: context.groundColour)
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: height))
        wantsLayer = true
        // The ground paints the look of the bar (`BarGroundView`), so this layer stays clear over it.
        layer?.backgroundColor = NSColor.clear.cgColor
        // The slats go in first, so that they sit above the ground and below the insertion marker and the cells that
        // come after them.
        if let gridSlats {
            addSubview(gridSlats)
        }
        if editor != nil {
            registerForDraggedTypes([EditPayload.pasteboardType])
            insertionMarker.wantsLayer = true
            insertionMarker.layer?.backgroundColor = BarTheme.insertionMarker.cgColor
            insertionMarker.isHidden = true
            addSubview(insertionMarker)
        }
        reposition(items: items, animated: false)
    }

    required init?(coder: NSCoder) {
        fatalError("BarLayerView is created in code only")
    }

    /// Fades the slats in the first time this layer is in a window, and only when the caller asked for that fade:
    /// the caller decides, once per edit session, whether a layer fades the grid in. A layer that moves between
    /// windows keeps the slats it has already faded in.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, !didFadeInGridSlats else { return }
        didFadeInGridSlats = true
        gridSlats?.fadeIn()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    /// Shows how long is left of the return time as the countdown line under the pin, or hides the line when
    /// `countdown` is nil. Nothing is shown in edit mode, where the pin is inert, or on a bar with no pin.
    func showCountdown(_ countdown: ReturnCountdown?) {
        guard editor == nil, pin != nil else {
            countdownLine.isHidden = true
            return
        }
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        countdownLine.show(countdown, reduceMotion: reduceMotion)
    }

    /// Shows the system's current values in the controls of this group.
    func refreshControls() {
        for case let control as BarRefreshable in subviews {
            control.refresh()
        }
    }

    /// Shows `items` in this group, placed as Core's layout places them, with the pin and the group switch of the
    /// right-end block after them.
    /// An item keeps its views only while it is unchanged (`CellReuse`), so a drag that moves an item moves
    /// that item's own views. Items that are gone or changed lose their old views, except the item being resized,
    /// whose overlay stays while its item view is built again. Views that already existed glide to their places
    /// when `animated`; new views appear in place. The switch keeps its views in
    /// `switchCell`, the pin in `pinView`, both apart from the items, so no item id can share them. The pin is
    /// placed by its own index, `items.count + 1`, and is never read out of `items`.
    func reposition(items: [BarItem], animated: Bool) {
        let layout = layoutFor(items: items)
        droppedCount = layout.dropped
        var kept: [String: BarCell] = [:]
        var keptSwitch: BarCell?
        var keptPin = false
        for placement in layout.placements {
            let frame = placementFrame(placement)
            // The switch keeps index `items.count`, and the pin the one after it, at the right end after the items.
            if let switchItem, placement.index == items.count {
                keptSwitch = placeCell(
                    switchItem, at: frame, animated: animated, shown: switchCell, isSwitch: true)
            } else if placement.index == items.count + 1 {
                keptPin = placePin(at: frame, animated: animated)
            } else {
                let item = items[placement.index]
                kept[item.id] = placeCell(
                    item, at: frame, animated: animated, shown: cells[item.id], isSwitch: false)
            }
        }
        forgetGoneItems(in: kept)
        cells = kept
        // A kept item keeps its overlay, so each overlay hears of the change: its lock, grip or swap may differ now.
        for cell in kept.values {
            cell.overlay?.refresh()
        }
        // A switch or a pin that is no longer placed takes its views away. A placed one keeps them, or has new ones.
        switchCell = keepSwitch(keptSwitch)
        keepPin(placed: keptPin)
        placeMarker(in: layout.placements)
    }

    /// The layout of `items` in this layer: the items, then the right-end block, the pin and the switch, each with
    /// the width it takes when the bar has it.
    private func layoutFor(items: [BarItem]) -> LayoutResult {
        LayoutEngine.layout(
            items, width: width, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset,
            switchWidth: switchItem == nil ? nil : ItemDefaults.groupSwitchWidth,
            pinWidth: pin == nil ? nil : ItemDefaults.pinWidth)
    }

    /// Takes the views of the items the layout did not place away.
    private func forgetGoneItems(in kept: [String: BarCell]) {
        for (id, cell) in cells where kept[id] == nil {
            cell.remove()
        }
    }

    /// Answers with the switch's views to keep: `kept` when the layout placed the switch, and nil when it did not,
    /// which takes the old views away here.
    private func keepSwitch(_ kept: BarCell?) -> BarCell? {
        if kept == nil {
            switchCell?.remove()
        }
        return kept
    }

    /// Keeps the pin's views when the layout placed the pin, and takes them away when it did not.
    private func keepPin(placed: Bool) {
        if !placed {
            dropPin()
        }
    }

    /// The frame one placement takes in this layer: the row's height, inset top and bottom.
    private func placementFrame(_ placement: Placement) -> NSRect {
        NSRect(
            x: placement.x, y: BarTheme.itemInset, width: placement.width,
            height: height - 2 * BarTheme.itemInset)
    }

    /// Places the pin's views at `frame` and the countdown line under it, and says whether the layout placed a pin.
    /// The pin is built once and then kept, so its views glide like the other cells once they exist.
    private func placePin(at frame: NSRect, animated: Bool) -> Bool {
        guard let pin else { return false }
        let shown = pinView
        let view = shown ?? makePin(look: pin.look)
        if shown == nil {
            pinView = view
        }
        move(view, to: frame, animated: animated && shown != nil)
        placeCountdown(under: frame)
        return true
    }

    /// Builds the pin's views from `pin.look` and puts them in this layer under the countdown line, which is added
    /// after them so that it draws over the pin. The pin is dimmed in edit mode, as the switch is, and disabled, so it
    /// is dimmed and takes no press, while no app is known.
    private func makePin(look: PinLook) -> BarButton {
        let view = ButtonItemFactory.makePinView(look: look, context: context)
        view.isEnabled = look.isEnabled
        addSubview(view)
        addSubview(countdownLine)
        if editor != nil {
            dimPin(view)
        }
        return view
    }

    /// Takes the pin's views away, since the layout placed no pin: no pin means no countdown line either.
    private func dropPin() {
        pinView?.removeFromSuperview()
        pinView = nil
        countdownLine.isHidden = true
    }

    /// Moves the pin's views to `frame`, gliding when `animated`, in the bar's move time. The countdown line is put
    /// under it by `placeCountdown(under:)`.
    private func move(_ view: NSView, to frame: NSRect, animated: Bool) {
        guard view.frame != frame else { return }
        guard animated else {
            view.frame = frame
            return
        }
        NSAnimationContext.runAnimationGroup { group in
            group.duration = BarTheme.moveDuration
            view.animator().frame = frame
        }
    }

    /// Puts the countdown line under the pin's frame: `BarTheme.countdownInset` in from each side and
    /// `BarTheme.countdownBottomInset` above the bottom edge. This view is not flipped, so the y grows upward.
    /// In edit mode the line stays hidden, with the pin itself inert.
    private func placeCountdown(under frame: NSRect) {
        guard editor == nil else {
            countdownLine.isHidden = true
            return
        }
        let inset = BarTheme.countdownInset
        countdownLine.frame = NSRect(
            x: frame.minX + inset, y: frame.minY + BarTheme.countdownBottomInset,
            width: max(0, frame.width - 2 * inset), height: BarTheme.countdownHeight)
    }

    /// Shows the pin in edit mode the way the switch is shown: dimmed, refusing keyboard focus, and with no
    /// countdown line over it.
    private func dimPin(_ view: BarButton) {
        view.alphaValue = BarTheme.inertSwitchAlpha
        EditFocusGuard.refuseFocus(in: view)
        countdownLine.isHidden = true
    }

    /// The slat layer of a bar of `width` and `height`: one slat at the start of every grid unit of the bar, filled
    /// with the ink that the bar's ground takes. `ground` is the ground colour of the applied look, the one the bar
    /// paints, so the slats match the bar whatever its colour. The width of a layer never changes, since the bar
    /// builds a new view on a width change, so the slats are worked out once here.
    private static func makeGridSlats(width: CGFloat, height: CGFloat, ground: HexColor) -> GridSlatsView {
        GridSlatsView(
            frame: NSRect(x: 0, y: 0, width: width, height: height),
            slats: GridSlats.positions(barWidth: width),
            peak: BarTheme.editGridPeakColour(onGround: ground))
    }

    /// The views in `shown` when they still match `item`, or nil. Views that no longer match are removed here, so
    /// that the caller builds new ones from the new item.
    private static func reusableCell(_ shown: BarCell?, for item: BarItem) -> BarCell? {
        guard let shown else { return nil }
        guard CellReuse.keepsViews(shown: shown.item, next: item) else {
            shown.remove()
            return nil
        }
        return shown
    }

    /// Puts the views of `item` at `frame`, as `CellReuse.change` says. The views in `shown` move there while they
    /// still match the item. The item being resized, when it changed, gets a new item view under the overlay that
    /// holds the press (`replaceItemView`). Otherwise the views in `shown` are removed and new views are built.
    /// `isSwitch` styles the switch's views.
    private func placeCell(
        _ item: BarItem, at frame: NSRect, animated: Bool, shown: BarCell?, isSwitch: Bool
    ) -> BarCell {
        if let shown, let overlay = shown.overlay,
            CellReuse.change(shown: shown.item, next: item, resizingID: editor?.resizingItemID)
                == .replaceItemView
        {
            return replaceItemView(of: shown, overlay: overlay, with: item, at: frame, animated: animated)
        }
        let reused = BarLayerView.reusableCell(shown, for: item)
        let cell = reused ?? makeCell(for: item, isSwitch: isSwitch)
        cell.place(frame, animated: animated && reused != nil)
        return cell
    }

    /// Builds the item view of `item` again while its own resize goes on, and keeps `overlay`, the overlay that holds
    /// the press. The new view goes under the overlay, so the overlay keeps the mouse. It starts where the overlay is,
    /// so the view and the overlay glide to `frame` together. The old view is taken away, and keyboard focus is
    /// refused again, since the overlay covers the new view.
    private func replaceItemView(
        of shown: BarCell, overlay: EditItemOverlay, with item: BarItem, at frame: NSRect, animated: Bool
    ) -> BarCell {
        let view = itemView(for: item, isSwitch: false)
        EditFocusGuard.refuseFocus(in: view)
        addSubview(view, positioned: .below, relativeTo: overlay)
        shown.view.removeFromSuperview()
        overlay.cover(view)
        view.frame = overlay.frame
        let cell = BarCell(item: item, view: view, overlay: overlay)
        cell.place(frame, animated: animated)
        return cell
    }

    /// Makes the views of one item: its own view and, in edit mode, the overlay that takes its mouse events. In edit
    /// mode the item's controls also refuse keyboard focus, since the overlay sits over them. The group switch gets no
    /// overlay and is dimmed in edit mode, so it does nothing while its group is edited.
    private func makeCell(for item: BarItem, isSwitch: Bool) -> BarCell {
        let view = itemView(for: item, isSwitch: isSwitch)
        addSubview(view)
        guard let editor else {
            return BarCell(item: item, view: view, overlay: nil)
        }
        EditFocusGuard.refuseFocus(in: view)
        if isSwitch {
            view.alphaValue = BarTheme.inertSwitchAlpha
            return BarCell(item: item, view: view, overlay: nil)
        }
        let isSpacer = item.kind == .spacer
        let overlay = EditItemOverlay(
            payload: .barItem(id: item.id), covering: view, removable: true, draggable: true,
            outlined: isSpacer, markStyle: isSpacer ? BarTheme.editSpacerMarkStyle : BarTheme.editMarkStyle,
            editor: editor)
        addSubview(overlay)
        return BarCell(item: item, view: view, overlay: overlay)
    }

    /// The view of one item. The group switch is built with its own look, so its symbol is never dropped and its
    /// words come from `GroupSwitchLook`. The More of an app view is drawn by its own view before the factory of its
    /// kind, since it is an item of the spacer kind; the bar draws the items it is given and never assumes a More.
    /// Every other item is built by the factory of its kind.
    private func itemView(for item: BarItem, isSwitch: Bool) -> NSView {
        if isSwitch, let groupSwitch {
            return switchButton(for: item, groupSwitch: groupSwitch)
        }
        if let moreID = context.moreID, item.id == moreID {
            return ButtonItemFactory.makeMoreView(item: item, context: context)
        }
        return BarItemViewFactories.factory(for: item.kind).makeView(for: item, context: context)
    }

    /// The button of the group switch: its look, the app's icon for an app view, and the hold or the right click that
    /// asks for the picker when the switch shows the chevron.
    private func switchButton(for item: BarItem, groupSwitch: GroupSwitch) -> BarButton {
        let button = ButtonItemFactory.makeSwitchView(
            item: item, look: groupSwitch.look, showsChevron: groupSwitch.showsChevron,
            appBundleID: groupSwitch.appBundleID, context: context)
        if groupSwitch.showsChevron {
            // A hold or a right click on the switch asks for the picker. The owner decides whether it opens.
            button.onHold = { [weak self, weak button] in
                guard let self, let button else { return }
                self.requestPicker(from: button)
            }
        }
        return button
    }

    /// Hands the owner the frame of the switch's button and the frame of this bar's display, both in top-left global
    /// coordinates, the space the picker is placed in. Nothing is handed over while the bar is on no screen.
    private func requestPicker(from button: NSView) {
        guard let window, let screen = window.screen else { return }
        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        onOpenPicker?(BarGeometry.topLeftFrame(for: anchor), BarGeometry.topLeftFrame(for: screen.frame))
    }

    /// Shows the marker in the gap where a dragged popup item would go, and hides it when none is previewed.
    private func placeMarker(in placements: [Placement]) {
        guard let index = editor?.insertionIndex else {
            insertionMarker.isHidden = true
            return
        }
        let gapCentre: CGFloat
        if let next = placements.first(where: { $0.index >= index }) {
            gapCentre = next.x - BarMargins.gap / 2
        } else {
            gapCentre = (placements.last.map { $0.x + $0.width } ?? 0) + BarMargins.gap / 2
        }
        let markerWidth = BarTheme.insertionMarkerWidth
        insertionMarker.frame = NSRect(
            x: gapCentre - markerWidth / 2, y: BarTheme.itemInset, width: markerWidth,
            height: height - 2 * BarTheme.itemInset)
        insertionMarker.isHidden = false
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        dragOperation(for: sender)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        dragOperation(for: sender)
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        editor?.dragLeftBar()
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        editor?.drop(atX: pointX(of: sender)) ?? false
    }

    private func dragOperation(for sender: any NSDraggingInfo) -> NSDragOperation {
        guard let editor else { return [] }
        return editor.dragMoved(toX: pointX(of: sender)) ? .move : []
    }

    /// The x of a drag in this group's own coordinates.
    private func pointX(of sender: any NSDraggingInfo) -> CGFloat {
        convert(sender.draggingLocation, from: nil).x
    }
}

/// The group switch at the right end of a bar: the group it leads to, shown by its name and symbol, or by the app's
/// icon and name for an app view. It is not one of the group's items, so it is not in the config and cannot be removed
/// or moved.
struct GroupSwitch: Equatable {
    /// The id of the group the switch leads to.
    let id: GroupID
    /// The words and the icon names of the group the switch leads to, from `GroupSwitchLook`.
    let look: GroupSwitchLook
    /// Whether the switch shows the picker's chevron, and opens the picker on a hold or a right click. The bar sets it
    /// from `GroupPicker.isAvailable` when it builds the switch. False unless the caller says otherwise.
    var showsChevron = false
    /// The bundle id of the app an app view's switch leads to, whose icon the switch draws when the system finds the
    /// app. Nil for the switch of a group.
    var appBundleID: String?

    init(target: BarGroup, showsChevron: Bool = false) {
        id = target.id
        look = GroupSwitchLook(target: target)
        self.showsChevron = showsChevron
    }

    /// The button the bar draws for the switch: an in-memory item that presses the switch's action, titled and drawn
    /// with the target group's name and the first icon name the system knows, at the width the layout
    /// reserves for the switch. The switch's own view takes its title and its words from `look`.
    var barItem: BarItem {
        BarItem(
            id: "group-switch", kind: .button(.switchGroup(id)), title: look.title,
            symbol: SymbolImage.firstKnownName(in: look.symbolCandidates),
            width: .fixed(ItemDefaults.groupSwitchWidth))
    }
}

extension GroupSwitch {
    /// The switch that leads to the app view of the app `bundleID`, drawn with the app's name. Its id is the app view's
    /// id, and its look is the look of a group of that name, so its words and its tooltip, "Switch to <name>", come
    /// from `GroupSwitchLook`. The bar draws the app's own icon on it when the system finds the app.
    init(appName: String, bundleID: String) {
        self.init(target: BarGroup(id: GroupID.appView, name: appName, items: []))
        appBundleID = bundleID
    }
}

/// The pin button at the right end of a bar that has a group switch: it pins the view on screen for the app in front,
/// and shows whether that view is the app's main view. It is not one of the group's items, so it is not in the config
/// and cannot be removed or moved.
struct BarPin: Equatable {
    /// The on state, the tooltip and the VoiceOver words of the pin, from `PinLook`.
    let look: PinLook
}

/// The views of one item on a bar layer: its own view and, in edit mode, the overlay that covers it. The item is the one
/// the views were built from.
private struct BarCell {
    let item: BarItem
    let view: NSView
    let overlay: EditItemOverlay?

    /// Puts both views at `frame`. The overlay always covers the item view exactly.
    func place(_ frame: NSRect, animated: Bool) {
        guard view.frame != frame else { return }
        guard animated else {
            view.frame = frame
            overlay?.frame = frame
            return
        }
        NSAnimationContext.runAnimationGroup { group in
            group.duration = BarTheme.moveDuration
            view.animator().frame = frame
            overlay?.animator().frame = frame
        }
    }

    func remove() {
        view.removeFromSuperview()
        overlay?.removeFromSuperview()
    }
}
