import Foundation

/// A builder button before it is added or saved. It holds the target of each kind, so the entry of a kind
/// survives a change of kind while the sheet lives. Until the user types a title or picks an icon, both
/// follow the target and the kind. `item(id:)` is the bar item the button becomes, and `note` is the one
/// line of guidance the sheet shows.
public struct ButtonDraft: Equatable, Sendable {
    /// The most characters a title takes: the upper limit of a group name, so the bar cuts nothing more.
    public static let titleLimit = GroupLimits.nameLengthRange.upperBound
    /// The note shown when a typed web address is not an http or https address with a host.
    public static let websiteNote =
        "Enter a web address that starts with http or https, or just the name, like example.com."
    /// The note shown when the target is complete and the title is blank.
    public static let titleNote = "Enter a title."

    /// The kind the Type pop-up shows.
    public private(set) var type: ButtonType
    /// The app chosen for Open App, nil until one is chosen.
    public private(set) var appURL: URL?
    /// The address as the user typed it for Open Website.
    public private(set) var websiteText: String
    /// The shortcut recorded for Send Shortcut, nil until one is recorded.
    public private(set) var shortcut: ButtonShortcut?
    /// The script chosen for Run Script, empty until one is chosen.
    public private(set) var scriptPath: String
    /// The text, the Return flag, the Works in list and the steps of a macro, kept while the sheet lives.
    public private(set) var macro = MacroDraft()
    /// The title: the user's own text once typed, and until then the name the target gives.
    public private(set) var title: String
    /// The icon the button shows.
    public private(set) var icon: ButtonIcon
    /// The colour of a symbol icon, or nil. It is kept only with a symbol, so a file never drops it.
    public private(set) var symbolColor: HexColor?
    private var titleIsUserSet = false
    private var iconIsUserSet = false

    /// A new draft of `type` with no target chosen, so Add is not allowed yet.
    public init(type: ButtonType = .openApp) {
        self.type = type
        self.websiteText = ""
        self.scriptPath = ""
        self.title = ""
        self.icon = type.defaultIcon
    }

    /// The draft that edits `item`, or nil when the builder may not change it. The item's kind, target,
    /// title and icon are the starting values, and they count as set by the user, so a later change of
    /// target keeps them. The exception is an App Icon on a kind other than Open App: it is not a pick, so
    /// that kind's icon shows.
    public init?(editing item: BarItem) {
        guard case .button(let action) = item.kind, let kind = Self.kind(of: action),
            ButtonEditability.isEditable(item)
        else { return nil }
        self.init(type: kind)
        adoptTarget(of: action)
        macro.worksIn = item.worksIn
        title = String(item.title.prefix(Self.titleLimit))
        titleIsUserSet = true
        icon = Self.icon(of: item)
        iconIsUserSet = true
        releaseAppIconOutsideOpenApp()
        refreshFillIns()
        symbolColor = item.symbol == nil ? nil : item.symbolColor
    }

    /// Makes the draft Open App with `url` as the app, when `url` is an app file. Any other file is refused,
    /// and the draft stays as it was. Dropping an app switches the kind to Open App.
    @discardableResult
    public mutating func chooseApp(_ url: URL) -> Bool {
        guard ButtonEditability.isAppFile(url) else { return false }
        appURL = url
        type = .openApp
        refreshFillIns()
        return true
    }

    /// Switches the kind. The entry of every other kind stays as it was.
    public mutating func setType(_ newType: ButtonType) {
        type = newType
        releaseAppIconOutsideOpenApp()
        refreshFillIns()
    }

    /// Sets the address as typed. It becomes the target only when it is valid.
    public mutating func setWebsite(_ text: String) {
        websiteText = text
        refreshFillIns()
    }

    /// Sets the recorded shortcut, or clears it with nil.
    public mutating func setShortcut(_ newShortcut: ButtonShortcut?) {
        shortcut = newShortcut
        refreshFillIns()
    }

    /// Sets the script to run. An empty path means no script yet.
    public mutating func setScriptPath(_ path: String) {
        scriptPath = path
        refreshFillIns()
    }

    /// Sets the text a Type Text button types, as typed. It becomes the target only when it can be typed.
    public mutating func setText(_ text: String) {
        macro.text = text
        refreshFillIns()
    }

    /// Sets whether Return is pressed after the text. A Return needs an approval before the button runs.
    public mutating func setPressReturn(_ pressReturn: Bool) {
        macro.pressReturn = pressReturn
    }

    /// Sets the apps a macro button works in, each app once and in the order given. A blank app names no app, so it
    /// is dropped, as the file form would refuse it. An empty list means any app.
    public mutating func setWorksIn(_ apps: [String]) {
        var kept: [String] = []
        for app in apps where !app.isEmpty && !kept.contains(app) {
            kept.append(app)
        }
        macro.worksIn = kept
    }

    /// Sets the steps of a Run Steps button, in order. The title follows the first step until the user types one.
    public mutating func setSteps(_ steps: [StepDraft]) {
        macro.steps = steps
        refreshFillIns()
    }

    /// Sets the title the user typed. Line breaks and other control characters are removed, and the title is
    /// cut to `titleLimit` characters. Spaces are kept as typed, and are trimmed only in the made button.
    public mutating func setTitle(_ text: String) {
        let dropped = CharacterSet.controlCharacters.union(.newlines)
        let cleaned = String(text.unicodeScalars.filter { !dropped.contains($0) })
        title = String(cleaned.prefix(Self.titleLimit))
        titleIsUserSet = true
    }

    /// Sets the icon the user picked. App Icon belongs to Open App only, so on another kind it is not a pick:
    /// the kind's default symbol shows instead, and the colour of the symbol it replaces goes with it.
    public mutating func setIcon(_ newIcon: ButtonIcon) {
        guard newIcon != .appIcon || type == .openApp else {
            icon = type.defaultIcon
            symbolColor = nil
            iconIsUserSet = false
            return
        }
        icon = newIcon
        iconIsUserSet = true
    }

    /// Sets the symbol colour, or clears it with nil. The colour applies to a symbol icon only.
    public mutating func setSymbolColor(_ color: HexColor?) {
        symbolColor = color
    }

    /// The action the target makes, or nil while the target is missing or not valid.
    public var targetAction: BarAction? {
        switch type {
        case .openApp:
            return appURL.map { BarAction.openURL($0) }
        case .openWebsite:
            return ButtonWebAddress.url(from: websiteText).map { BarAction.openURL($0) }
        case .sendShortcut:
            return shortcut.map { BarAction.keystroke(keyCode: $0.keyCode, modifiers: $0.modifiers) }
        case .runScript:
            return scriptPath.isEmpty ? nil : BarAction.runScript(path: scriptPath)
        case .typeText:
            return macro.typeTextAction
        case .runSteps:
            return macro.stepsAction
        }
    }

    /// The one line of guidance the sheet shows: the address note when a typed address is not valid, then the
    /// title note when the target is complete and the title is blank. Nil when there is nothing to say.
    public var note: String? {
        if type == .openWebsite, !Self.isBlank(websiteText), ButtonWebAddress.url(from: websiteText) == nil {
            return Self.websiteNote
        }
        if let macroNote {
            return macroNote
        }
        if targetAction != nil, Self.isBlank(title) {
            return Self.titleNote
        }
        return nil
    }

    /// The note of the macro entry of the kind: why the text cannot be typed, or why a step cannot run. Nil for the
    /// other kinds.
    private var macroNote: String? {
        switch type {
        case .typeText:
            macro.typeNote
        case .runSteps:
            macro.stepsNote
        case .openApp, .openWebsite, .sendShortcut, .runScript:
            nil
        }
    }

    /// True when Add is allowed: the target is complete and the title is not blank.
    public var canAdd: Bool {
        targetAction != nil && !Self.isBlank(title)
    }

    /// The id the button starts from, made from its title. The session makes it unique.
    public var baseID: String {
        ButtonIdentity.baseID(forTitle: title)
    }

    /// The bar item the button becomes under `id`, or nil while Add is not allowed. The width is left to the
    /// session, which fits it to the icon and title. The title is trimmed, and a colour is kept only with a
    /// symbol.
    public func item(id: String) -> BarItem? {
        guard canAdd, let action = targetAction else { return nil }
        return makeItem(id: id, action: action)
    }

    /// The bar item the sheet previews under `id`: the button as `item(id:)` makes it, even while the target is
    /// incomplete. The preview draws the item and never presses it, so an incomplete target shows a placeholder
    /// action that is never run. The item is never saved.
    public func previewItem(id: String) -> BarItem {
        makeItem(id: id, action: targetAction ?? Self.previewAction)
    }

    /// The action a preview holds while the target is incomplete: Esc, a plain key that no preview ever presses.
    private static let previewAction = BarAction.keystroke(keyCode: 53, modifiers: [])

    /// The bar item of `action` under `id`, with the trimmed title, the symbol and its colour, and the picture or app
    /// icon the icon holds.
    private func makeItem(id: String, action: BarAction) -> BarItem {
        BarItem(
            id: id, kind: .button(action), title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            symbol: symbolName, symbolColor: symbolName == nil ? nil : symbolColor, image: pictureImage,
            worksIn: worksInOfType)
    }

    /// The Works in list the made button keeps: the macro's list for Type Text and Run Steps, and none for any other
    /// kind.
    private var worksInOfType: [String] {
        switch type {
        case .typeText, .runSteps:
            macro.worksIn
        case .openApp, .openWebsite, .sendShortcut, .runScript:
            []
        }
    }

    /// Sets the target-derived title and icon, unless the user has set them.
    private mutating func refreshFillIns() {
        if !titleIsUserSet {
            title = String(fillInTitle.prefix(Self.titleLimit))
        }
        if !iconIsUserSet {
            icon = type.defaultIcon
        }
    }

    /// App Icon belongs to Open App only. On any other kind an App Icon is not the user's pick, so it is
    /// released and the kind's default icon shows.
    private mutating func releaseAppIconOutsideOpenApp() {
        if type != .openApp, icon == .appIcon {
            iconIsUserSet = false
        }
    }

    /// The name the current target gives, which fills the title until the user types one.
    private var fillInTitle: String {
        switch type {
        case .openApp:
            return appURL.map(ButtonNames.app) ?? ""
        case .openWebsite:
            return ButtonWebAddress.url(from: websiteText).map(ButtonNames.website) ?? ""
        case .sendShortcut:
            return shortcut.map { ShortcutText.text(keyCode: $0.keyCode, modifiers: $0.modifiers) } ?? ""
        case .runScript:
            return ButtonNames.scriptTitle(scriptPath)
        case .typeText:
            return macro.typeFillInTitle
        case .runSteps:
            return macro.stepsFillInTitle
        }
    }

    /// Sets the target of a stored action, in the entry of the kind it belongs to.
    private mutating func adoptTarget(of action: BarAction) {
        switch action {
        case .openURL(let url) where ButtonEditability.isAppFile(url):
            appURL = url
        case .openURL(let url):
            websiteText = url.absoluteString
        case .keystroke(let keyCode, let modifiers):
            shortcut = ButtonShortcut(keyCode: keyCode, modifiers: modifiers)
        case .runScript(let path):
            scriptPath = path
        case .typeText(let text, let pressReturn):
            macro.text = text
            macro.pressReturn = pressReturn
        case .steps(let steps):
            macro.steps = steps.map(StepDraft.init(step:))
        case .mediaKey, .switchGroup, .appCommand:
            break
        }
    }

    /// The kind a stored action belongs to, or nil for an action no builder kind makes.
    private static func kind(of action: BarAction) -> ButtonType? {
        switch action {
        case .openURL(let url):
            return ButtonEditability.isAppFile(url) ? .openApp : .openWebsite
        case .keystroke:
            return .sendShortcut
        case .runScript:
            return .runScript
        case .typeText:
            return .typeText
        case .steps:
            return .runSteps
        case .mediaKey, .switchGroup, .appCommand:
            return nil
        }
    }

    /// The icon a stored item shows, as the bar draws it: an image wins over a symbol (BarItem.image), so an
    /// app icon or picture is shown in place of a symbol, and a symbol shows only when there is no image.
    private static func icon(of item: BarItem) -> ButtonIcon {
        switch item.image {
        case .appIcon:
            return .appIcon
        case .picture(let name):
            return .picture(name)
        case nil:
            guard let symbol = item.symbol else { return .noIcon }
            return .symbol(symbol)
        }
    }

    /// The symbol name of a symbol icon, or nil for any other icon.
    private var symbolName: String? {
        if case .symbol(let name) = icon {
            return name
        }
        return nil
    }

    /// The picture or app icon of the item, or nil for a symbol or no icon.
    private var pictureImage: ItemImage? {
        switch icon {
        case .noIcon, .symbol:
            return nil
        case .appIcon:
            return .appIcon
        case .picture(let name):
            return .picture(name)
        }
    }

    private static func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
