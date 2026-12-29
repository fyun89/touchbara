import AppKit
import QuartzCore
import TouchbaraCore

/// The mini screen's map: a small picture of the screen, one outline per app window, drawn back to front so the front
/// window covers the ones behind it. The app's icon and name go on the outlines that have room for them. The map is a
/// group in the accessibility tree with one element per window, read as '<app name> window'. A window's title is never
/// read or drawn. The map draws and reports only: a touch adapter reads the gestures and calls the trail methods.
/// The ground of the map and the fill of each outline are drawn at the two opacities the settings give,
/// which the presenter sets from the scene it presents, while the lines, the icons and the names stay solid.
/// The view is flipped, since the window list has a top-left origin. Main thread only.
final class MiniScreenMapView: NSView {
    /// The outlines to draw, back to front, so the last is the front-most. A new list redraws the map and rebuilds the
    /// accessibility elements, but only when it differs from the old one: the list is refreshed four times a second,
    /// and a rebuild on every refresh would take VoiceOver off the window it is on.
    var outlines: [MiniScreenOutline] = [] {
        didSet {
            guard outlines != oldValue else { return }
            keepIcons(for: outlines)
            rebuildElements()
            needsDisplay = true
        }
    }

    /// The process of the app in front, whose windows take the blue, thicker line. Nil marks none.
    var frontAppPID: pid_t? {
        didSet {
            guard frontAppPID != oldValue else { return }
            needsDisplay = true
        }
    }

    /// True while Accessibility is not granted, so no windows can be read. The map then shows the note and nothing
    /// else changes.
    var accessibilityMissing: Bool = false {
        didSet {
            guard accessibilityMissing != oldValue else { return }
            needsDisplay = true
        }
    }

    /// The alpha the ground of the map is drawn at, from the map opacity setting, which the presenter sets
    /// from the scene it presents. The outlines, the icons and the names do not follow it.
    var mapOpacity: Double = MiniScreenOpacity.defaultMap {
        didSet {
            guard mapOpacity != oldValue else { return }
            needsDisplay = true
        }
    }

    /// The alpha the fill of each window's outline is drawn at, from the window opacity setting, which the
    /// presenter sets from the scene it presents. The line around an outline, the blue line of the front app,
    /// the icons and the names stay solid whatever this holds.
    var windowOpacity: Double = MiniScreenOpacity.defaultWindow {
        didSet {
            guard windowOpacity != oldValue else { return }
            needsDisplay = true
        }
    }

    /// Called when VoiceOver presses an outline's element. Nil until a caller sets it.
    var onPressOutline: ((MiniScreenOutline) -> Void)?

    /// One element per outline, front-most first: the order VoiceOver walks the map in. Rebuilt with `outlines`.
    private var elements: [MiniScreenOutlineElement] = []

    /// The icons of the apps drawn, by process. Each is looked up once per process, not on every draw.
    private var icons: [pid_t: NSImage] = [:]

    /// The processes with no icon to show, so that a missing icon is not looked up on every draw either.
    private var iconlessPids: Set<pid_t> = []

    /// The finger trail over the map, made when the first finger goes down.
    private lazy var trail = MiniScreenTrail(above: hostLayer)

    /// A map of `frame` with no outlines, no front app and no note. It is layer-backed, so the trail has a layer to
    /// sit above, and it is a group in the accessibility tree whose children `outlines` sets.
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(MiniScreenTheme.mapAccessibilityName)
    }

    required init?(coder: NSCoder) {
        fatalError("MiniScreenMapView is built in code only")
    }

    /// Coordinates are the window list's, with a top-left origin. AppKit only reads this, so it is overridden here.
    override var isFlipped: Bool { true }

    /// The map answers the first click, though the panel is never key and takes no focus.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// The finger went down at `point`, in this view's coordinates: the dot appears under it and the trail starts.
    func trailBegan(at point: CGPoint) {
        trail.began(at: point)
    }

    /// The finger moved to `point`: the dot follows it and the line reaches it. Out of order, the call does nothing.
    func trailMoved(to point: CGPoint) {
        trail.moved(to: point)
    }

    /// The finger lifted, or the touch was cancelled: the trail fades out. With no trail under way, nothing happens.
    func trailEnded() {
        trail.ended()
    }

    /// The ground, then the outlines back to front, each cut to the map's bounds, then the note while Accessibility is
    /// missing.
    override func draw(_ dirtyRect: NSRect) {
        drawGround()
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: bounds).setClip()
        for outline in outlines {
            drawOutline(outline)
        }
        NSGraphicsContext.restoreGraphicsState()
        if accessibilityMissing {
            drawNote()
        }
    }

    /// The ground of the map: the popup's background at `mapOpacity`, over the whole view.
    private func drawGround() {
        MiniScreenTheme.mapGround(opacity: mapOpacity).setFill()
        NSBezierPath(rect: bounds).fill()
    }

    /// One window's outline: its fill at `windowOpacity`, its line inside the frame, and its label. The front
    /// app's windows take the blue, thicker line and the rest take the map's grey one. A tiny window is drawn
    /// at the minimum size.
    private func drawOutline(_ outline: MiniScreenOutline) {
        let isFrontApp = outline.ownerPID == frontAppPID
        let lineColour = isFrontApp ? MiniScreenTheme.frontAppLine : MiniScreenTheme.outlineLine
        let lineWidth = isFrontApp ? MiniScreenTheme.frontAppLineWidth : MiniScreenTheme.outlineLineWidth
        let outlineFrame = Self.drawnFrame(of: outline)
        let radius = MiniScreenTheme.outlineCornerRadius
        MiniScreenTheme.outlineFill(opacity: windowOpacity).setFill()
        NSBezierPath(roundedRect: outlineFrame, xRadius: radius, yRadius: radius).fill()
        lineColour.setStroke()
        let border = outlineFrame.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
        let path = NSBezierPath(roundedRect: border, xRadius: radius, yRadius: radius)
        path.lineWidth = lineWidth
        path.stroke()
        drawLabel(of: outline, in: outlineFrame)
    }

    /// The app's icon and name, as one block centred in the outline when the outline shows both, so the icon rises to
    /// make room for the name. An outline that shows only the icon centres it. The icon keeps its own colours and is
    /// drawn respecting the map's flip. An app with no icon gets none. The name is the app's name, never a title.
    private func drawLabel(of outline: MiniScreenOutline, in outlineFrame: CGRect) {
        let blocks = Self.labelBlocks(
            in: outlineFrame, showsIcon: outline.showsIcon, showsName: outline.showsName)
        if let iconFrame = blocks.icon, let image = icon(for: outline.ownerPID) {
            image.draw(
                in: iconFrame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true,
                hints: nil)
        }
        if let nameFrame = blocks.name {
            let name = outline.appName as NSString
            name.draw(with: nameFrame, options: [.usesLineFragmentOrigin], attributes: Self.nameAttributes())
        }
    }

    /// The note shown while Accessibility is not granted, so that no windows can be read. It is centred in
    /// the map, on top of the outlines, and wrapped inside the map's width so that it is never cut. Below
    /// today's map opacity, the words sit on a plate of `MiniScreenTheme.notePlate`, so they stay readable on a
    /// map the user has faded; at today's opacity and above, the note sits on the ground as it does today.
    private func drawNote() {
        let note = MiniScreenTheme.accessibilityMissingNote as NSString
        let room = bounds.width - 2 * MiniScreenTheme.nameHorizontalInset
        let height = Self.noteHeight(in: room)
        let left = bounds.minX + MiniScreenTheme.nameHorizontalInset
        let noteFrame = CGRect(x: left, y: bounds.midY - height / 2, width: room, height: height)
        if mapOpacity < MiniScreenOpacity.defaultMap {
            let plate = Self.notePlateFrame(in: noteFrame)
            MiniScreenTheme.notePlate.setFill()
            NSBezierPath(
                roundedRect: plate, xRadius: MiniScreenTheme.outlineCornerRadius,
                yRadius: MiniScreenTheme.outlineCornerRadius
            ).fill()
        }
        note.draw(with: noteFrame, options: [.usesLineFragmentOrigin], attributes: Self.noteAttributes())
    }

    /// The size the wrapped note takes inside `room` points, as the text is drawn: the bounding rect AppKit
    /// gives it at the note's own attributes. Pure: the room in, the size out.
    private static func noteSize(in room: CGFloat) -> NSRect {
        let note = MiniScreenTheme.accessibilityMissingNote as NSString
        let box = NSSize(width: room, height: .greatestFiniteMagnitude)
        return note.boundingRect(
            with: box, options: [.usesLineFragmentOrigin], attributes: noteAttributes(), context: nil)
    }

    /// The height the note takes on as many lines as it needs inside `room` points, rounded up so that a rect
    /// that high takes the whole of its last line. Pure: the room in, the height out.
    private static func noteHeight(in room: CGFloat) -> CGFloat {
        ceil(noteSize(in: room).height)
    }

    /// The plate behind the note in the frame the note is drawn in: the wrapped text's own bounding rect, its
    /// width and its height rounded up, grown by `MiniScreenTheme.nameHorizontalInset` on every side and centred
    /// on that frame, so the words sit in a ground of their own. Pure: the frame in, the plate out.
    private static func notePlateFrame(in frame: CGRect) -> CGRect {
        let drawn = noteSize(in: frame.width)
        let inset = MiniScreenTheme.nameHorizontalInset
        let width = ceil(drawn.width) + 2 * inset
        let height = ceil(drawn.height) + 2 * inset
        return CGRect(x: frame.midX - width / 2, y: frame.midY - height / 2, width: width, height: height)
    }

    /// The frame an outline is drawn at: `outline.frame` grown from its origin on any side shorter than the minimum,
    /// so a tiny window stays a shape and never a hairline. Pure: the outline in, the frame out.
    private static func drawnFrame(of outline: MiniScreenOutline) -> CGRect {
        let minimum = MiniScreenTheme.outlineMinimumSide
        let width = max(outline.frame.width, minimum)
        let height = max(outline.frame.height, minimum)
        return CGRect(origin: outline.frame.origin, size: CGSize(width: width, height: height))
    }

    /// The frames of the label's icon and name, centred as one block in `frame`, and nil for a part not shown.
    /// Pure: the frame and what the outline shows in, the frames out.
    private static func labelBlocks(
        in frame: CGRect, showsIcon: Bool, showsName: Bool
    ) -> (icon: CGRect?, name: CGRect?) {
        let iconSide = MiniScreenTheme.miniScreenIconSize
        let inset = MiniScreenTheme.nameHorizontalInset
        let iconHeight = showsIcon ? iconSide : 0
        let nameHeight = showsName ? nameLineHeight : 0
        let gapHeight = showsIcon && showsName ? MiniScreenTheme.iconNameGap : 0
        let blockHeight = iconHeight + gapHeight + nameHeight
        let top = frame.midY - blockHeight / 2
        let iconFrame = CGRect(x: frame.midX - iconSide / 2, y: top, width: iconSide, height: iconSide)
        let nameWidth = frame.width - 2 * inset
        let nameTop = top + iconHeight + gapHeight
        let nameFrame = CGRect(x: frame.minX + inset, y: nameTop, width: nameWidth, height: nameHeight)
        return (showsIcon ? iconFrame : nil, showsName ? nameFrame : nil)
    }

    /// The height of one line of an app's name, rounded up so that a rect one line high takes the whole line.
    private static var nameLineHeight: CGFloat {
        let font = MiniScreenTheme.nameFont
        return (font.ascender - font.descender + font.leading).rounded(.up)
    }

    /// The attributes of an app's name: centred, one line, and cut at the tail when it is too long for its room.
    private static func nameAttributes() -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        paragraph.alignment = .center
        return [
            .font: MiniScreenTheme.nameFont,
            .foregroundColor: MiniScreenTheme.nameColour,
            .paragraphStyle: paragraph
        ]
    }

    /// The attributes of the note: centred and wrapped by word, so a narrow map takes it on as many lines as it needs.
    private static func noteAttributes() -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.alignment = .center
        return [
            .font: MiniScreenTheme.noteFont,
            .foregroundColor: MiniScreenTheme.noteColour,
            .paragraphStyle: paragraph
        ]
    }

    /// The icon of `pid`, looked up at most once: a found icon is kept, and so is a process with none to show.
    private func icon(for pid: pid_t) -> NSImage? {
        if let cached = icons[pid] {
            return cached
        }
        guard !iconlessPids.contains(pid) else { return nil }
        if let found = NSRunningApplication(processIdentifier: pid)?.icon {
            icons[pid] = found
            return found
        }
        iconlessPids.insert(pid)
        return nil
    }

    /// Drops the icons of the processes the new outline list no longer holds, so each icon is looked up while drawn.
    private func keepIcons(for list: [MiniScreenOutline]) {
        let drawn = Set(list.map(\.ownerPID))
        icons = icons.filter { drawn.contains($0.key) }
        iconlessPids = iconlessPids.intersection(drawn)
    }

    /// One element per outline, front-most first, the reverse of `outlines`, as the drawing puts the front on top.
    /// Each element reports its outline when VoiceOver presses it. Neither it nor the press keeps the map alive.
    private func rebuildElements() {
        elements = outlines.reversed().map { outline in
            MiniScreenOutlineElement(outline: outline, mapView: self) { [weak self] pressed in
                self?.onPressOutline?(pressed)
            }
        }
        setAccessibilityChildren(elements)
    }

    /// The layer the map draws into. The view is layer-backed from its init, so a missing layer is a programmer error.
    private var hostLayer: CALayer {
        guard let layer else {
            preconditionFailure("MiniScreenMapView is layer-backed, so it always has a layer")
        }
        return layer
    }
}

/// The finger trail of the map: a dot of `MiniScreenTheme.touchDotDiameter` under the finger and a line of
/// `MiniScreenTheme.trailWidth` through the points the finger has passed. Both are layers above the map's drawing,
/// in the map's flipped coordinates, so the trail is not in the accessibility tree. Main thread only.
private final class MiniScreenTrail {
    /// The dot under the finger: a square layer whose corners are rounded to a circle.
    private let dotLayer = CALayer()
    /// The line the finger has drawn, with round ends. Each move gives the layer a copy of `linePath`.
    private let lineLayer = CAShapeLayer()
    /// The path the finger has drawn since it went down, grown by each move. Nil when no trail is under way.
    private var linePath: CGMutablePath?
    /// True while a finger is down and a trail is being drawn.
    private var isUnderWay = false
    /// The generation of the latest trail start or fade. A fade's completion acts only in its own generation, so a
    /// fade that a newer trail or fade has overtaken leaves the map alone.
    private var fadeGeneration = 0

    /// A trail over `host`, hidden until a finger goes down. The line sits under the dot, so the dot marks the finger.
    init(above host: CALayer) {
        let side = MiniScreenTheme.touchDotDiameter
        let ink = MiniScreenTheme.trailInk.cgColor
        dotLayer.backgroundColor = ink
        dotLayer.cornerRadius = side / 2
        dotLayer.bounds = CGRect(origin: .zero, size: CGSize(width: side, height: side))
        dotLayer.isHidden = true
        lineLayer.strokeColor = ink
        lineLayer.fillColor = nil
        lineLayer.lineWidth = MiniScreenTheme.trailWidth
        lineLayer.lineCap = .round
        lineLayer.lineJoin = .round
        lineLayer.isHidden = true
        host.addSublayer(lineLayer)
        host.addSublayer(dotLayer)
    }

    /// The finger went down at `point`: the dot appears there and the trail starts from it. A trail still fading is
    /// cancelled at once, so a fast second touch leaves no dot of the first on the map.
    func began(at point: CGPoint) {
        fadeGeneration += 1
        isUnderWay = true
        let path = CGMutablePath()
        path.move(to: point)
        linePath = path
        resetLayers(shown: true)
        Self.withoutAnimation { dotLayer.position = point }
    }

    /// The finger moved to `point`: the dot follows it and the line reaches it. With no trail under way nothing
    /// happens, so a call out of order changes nothing.
    func moved(to point: CGPoint) {
        guard isUnderWay, let linePath else { return }
        linePath.addLine(to: point)
        Self.withoutAnimation {
            lineLayer.path = linePath.copy()
            dotLayer.position = point
        }
    }

    /// The finger lifted, or the touch was cancelled: the trail fades out over `MiniScreenTheme.trailFadeSeconds`.
    /// Under Reduce Motion the line is taken away at once and only the dot fades, over `BarTheme.moveDuration`.
    func ended() {
        guard isUnderWay else { return }
        isUnderWay = false
        guard NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            fadeOut(fadingLine: true, seconds: MiniScreenTheme.trailFadeSeconds)
            return
        }
        fadeOut(fadingLine: false, seconds: BarTheme.moveDuration)
    }

    /// Fades the trail out over `seconds` and takes it off the map when the fade ends. The dot always fades, and the
    /// line fades too unless Reduce Motion has it taken away at once.
    private func fadeOut(fadingLine: Bool, seconds: TimeInterval) {
        fadeGeneration += 1
        let generation = fadeGeneration
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self] in
            self?.finishFade(ofGeneration: generation)
        }
        if fadingLine {
            addFade(to: lineLayer, seconds: seconds)
        } else {
            Self.withoutAnimation { lineLayer.isHidden = true }
        }
        addFade(to: dotLayer, seconds: seconds)
        CATransaction.commit()
    }

    /// Takes the trail off the map after its fade. A fade that a newer trail or fade has overtaken leaves the map to
    /// that one, so its own generation is checked first.
    private func finishFade(ofGeneration generation: Int) {
        guard generation == fadeGeneration else { return }
        linePath = nil
        resetLayers(shown: false)
    }

    /// Removes the layers' animations, clears the line, and sets both layers back to full opacity. They are shown when
    /// `shown` is true and hidden otherwise. Nothing is animated.
    private func resetLayers(shown: Bool) {
        lineLayer.removeAllAnimations()
        dotLayer.removeAllAnimations()
        Self.withoutAnimation {
            lineLayer.path = nil
            lineLayer.isHidden = !shown
            dotLayer.isHidden = !shown
        }
        Self.setOpacity(1, of: lineLayer)
        Self.setOpacity(1, of: dotLayer)
    }

    /// One fade of a trail layer to nothing over `seconds`, from the opacity the layer holds now. The animation holds
    /// its end value until the trail is reset, so a fade that is stopped leaves nothing of the fade behind.
    private func addFade(to layer: CALayer, seconds: TimeInterval) {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = layer.opacity
        fade.toValue = Float.zero
        fade.duration = seconds
        fade.isRemovedOnCompletion = false
        fade.fillMode = .forwards
        layer.add(fade, forKey: "fade")
    }

    /// Runs `changes` with implicit animations turned off, so the layers take the change at once.
    private static func withoutAnimation(_ changes: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        changes()
        CATransaction.commit()
    }

    /// Sets the opacity of `layer` at once, with no animation.
    private static func setOpacity(_ value: Float, of layer: CALayer) {
        withoutAnimation { layer.opacity = value }
    }
}
