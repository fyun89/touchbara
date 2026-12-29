import AppKit
import TouchbaraCore

/// A press button. It shows its symbol and title, and runs its action when pressed.
///
/// A button that goes to a group the config no longer has keeps its width and says why it does nothing: it is
/// dimmed, and its tooltip and its accessible help carry the message Core writes for it.
struct ButtonItemFactory: BarItemViewFactory {
    func makeView(for item: BarItem, context: BarItemContext) -> NSView {
        guard case .button(let action) = item.kind else {
            preconditionFailure("ButtonItemFactory was given \(item.kind)")
        }
        let button = makeButton(for: item, context: context)
        // A preset button presses only while its app is in front, in any group, so its target is read from the item.
        let target = AppCopy.pressTarget(for: item)
        if case .runScript(let path) = action {
            button.onPress = Self.scriptPressHandler(
                id: item.id, title: item.title, path: path, target: target, context: context)
        } else {
            button.onPress = Self.pressHandler(
                action, target: target, actions: context.actions, onPress: context.onPress)
        }
        return button
    }

    /// The button of `item`: its icon and title as the labels rule shows them, its accessible name and its tooltip. A
    /// button whose target group is gone is disabled, and its tooltip carries the message.
    private func makeButton(for item: BarItem, context: BarItemContext) -> BarButton {
        let keepsTitle = context.keptTitles.contains(item.id)
        let icon = ButtonIcon.resolve(for: item, pictures: context.pictures)
        let label = BarItemLabel.make(
            for: item, icon: icon, labelsOn: context.labelsOn, keepsTitle: keepsTitle)
        let button = BarButton(
            title: label.title, symbol: label.image, width: item.width.preferred,
            badge: Self.badge(for: item))
        let help = context.help[item.id]
        // The accessible name is the words `BarItemLabel` picks: the preset help, else the hidden title that the
        // labels setting takes away. An app command button is named by its help and its app instead. The
        // missing-target message below is only the help, never the name.
        let name = Self.accessibleName(
            for: item, icon: icon, labelsOn: context.labelsOn, keepsTitle: keepsTitle, help: help)
        if let name {
            button.setAccessibilityLabel(name)
        }
        Self.applyState(
            to: button, item: item, context: context, icon: icon, keepsTitle: keepsTitle, help: help)
        // An app command button asks again at each refresh whether its app is on this Mac and running, so it wakes or
        // dims as the app launches or quits.
        if case .button(.appCommand) = item.kind {
            button.onRefresh = { [weak button] in
                guard let button else { return }
                Self.applyState(
                    to: button, item: item, context: context, icon: icon, keepsTitle: keepsTitle, help: help)
            }
        }
        return button
    }

    /// The accessible name of a button. An app command button is named by its help and its app, such as
    /// "Split side by side, Herdr"; any other button is named by the words `BarItemLabel` picks.
    private static func accessibleName(
        for item: BarItem, icon: ButtonIcon, labelsOn: Bool, keepsTitle: Bool, help: String?
    ) -> String? {
        if let name = AppCommandPresentation.accessibleName(for: item) {
            return name
        }
        return BarItemLabel.accessibleName(
            for: item, icon: icon, labelsOn: labelsOn, keepsTitle: keepsTitle, help: help)
    }

    /// Sets whether the button works, its symbol's tint and its tooltip. When it does not work, the tooltip gives the
    /// reason: the missing target, the script's tooltip, or the reason an app command button is dimmed. Each of the
    /// three is set only when it changes, since a set redraws the button or sets up its hover area again, and a
    /// refresh asks every half second.
    private static func applyState(
        to button: BarButton, item: BarItem, context: BarItemContext, icon: ButtonIcon, keepsTitle: Bool,
        help: String?
    ) {
        let blocked = blockedMessage(for: item, context: context)
        let enabled = blocked == nil
        if button.isEnabled != enabled {
            button.isEnabled = enabled
        }
        // The symbol colour applies to a drawn symbol on an enabled button only. A disabled button
        // draws its symbol in the disabled grey, and a picture or an app icon is never tinted.
        let tint = item.drawnSymbolColor(for: icon.choice, enabled: enabled).map { BarTheme.color($0) }
        if button.symbolTint != tint {
            button.symbolTint = tint
        }
        // Setting the tooltip also sets the button's accessible help to the same text. Its order is BarItemLabel's: the
        // missing target, the help, the hidden title, and the full title when the bar cuts the title short.
        let tooltip = BarItemLabel.tooltip(
            for: item, icon: icon, labelsOn: context.labelsOn, keepsTitle: keepsTitle,
            missingMessage: blocked,
            help: help,
            isTruncated: button.isTitleTruncated
        )
        if button.tooltip != tooltip {
            button.tooltip = tooltip
        }
    }

    /// The press of a button: it runs `action` for the app `target` names, unless the press guard refuses the press. A
    /// refused press is dropped: it does nothing, and the bar does not count it for the auto-return. Any other press is
    /// reported to the bar as `pressReport` says.
    static func pressHandler(
        _ action: BarAction, target: String?, actions: ActionDispatcher, onPress: @escaping (BarPress) -> Void
    ) -> () -> Void {
        let press = pressReport(action)
        return {
            guard actions.perform(action, target: target) else { return }
            onPress(press)
        }
    }

    /// The press of a script button: it starts the script at `path` for the button `id`, unless the press guard
    /// refuses the press for `target`. The script side decides the run and its outcome. A refused press is dropped,
    /// not counted.
    static func scriptPressHandler(
        id: String, title: String, path: String, target: String?, context: BarItemContext
    ) -> () -> Void {
        let actions = context.actions
        let scripts = context.scripts
        let onPress = context.onPress
        return {
            guard actions.startScript(target: target, { scripts.press(id: id, title: title, path: path) })
            else {
                return
            }
            onPress(.counted)
        }
    }

    /// The message of why `item` does nothing on the bar: a missing target, the tooltip of a script
    /// that cannot run, or the reason an app command button is dimmed. Nil when the button works.
    private static func blockedMessage(for item: BarItem, context: BarItemContext) -> String? {
        SwitchTargets.missingMessage(for: item, in: context.groups)
            ?? scriptBlockedMessage(for: item, context: context)
            ?? context.appCommands.blockedMessage(for: item)
    }

    /// The message of why a script button does nothing, which is the tooltip its look gives, or nil when `item`
    /// is not a script or the script runs.
    private static func scriptBlockedMessage(for item: BarItem, context: BarItemContext) -> String? {
        guard case .button(.runScript(let path)) = item.kind else { return nil }
        return context.scripts.look(id: item.id, path: path).tooltip
    }

    /// The report a press on this button gives the bar: a press that only switches to another group leaves the
    /// view on screen alone and is uncounted, and every other press acts on it and is counted.
    static func pressReport(_ action: BarAction) -> BarPress {
        if case .switchGroup = action {
            return .uncounted
        }
        return .counted
    }

    /// The views of the group switch: the target group's whole name and its icon, at the width the layout
    /// reserves for the switch. Its symbol is never dropped for lack of width, so a long name is cut with an
    /// ellipsis instead of losing its icon. The tooltip and the accessible name say where the button goes.
    ///
    /// `appBundleID` is the app of an app view: the switch then draws the app's own icon, and the group's default
    /// symbol when the system does not find the app. `showsChevron` draws the picker's chevron at the right end,
    /// which the switch shows with three or more groups.
    ///
    /// With the labels off the name is not drawn when the symbol is one the system knows, so the switch shows its
    /// icon alone, centred, at the same width (`GroupSwitchLook.drawnTitle`). The tooltip and the accessible name
    /// keep the whole name.
    static func makeSwitchView(
        item: BarItem, look: GroupSwitchLook, showsChevron: Bool = false, appBundleID: String? = nil,
        context: BarItemContext
    ) -> BarButton {
        guard case .button(let action) = item.kind else {
            preconditionFailure("The group switch was given the kind \(item.kind)")
        }
        let appIcon = appBundleID.flatMap { Self.appIcon(bundleID: $0) }
        let symbol = appIcon ?? SymbolImage.make(named: item.symbol, description: look.tooltip)
        let title = look.drawnTitle(labelsOn: context.labelsOn, symbolKnown: symbol != nil)
        let button = BarButton(
            title: title, symbol: symbol, width: item.width.preferred, keepsSymbol: true,
            centresUnit: true, showsChevron: showsChevron)
        button.tooltip = look.tooltip
        button.setAccessibilityLabel(look.accessibilityLabel)
        let actions = context.actions
        let onPress = context.onPress
        button.onPress = {
            actions.perform(action)
            onPress(.uncounted)
        }
        return button
    }

    /// The app badge of an app command button: the icon of its app at the badge size. Nil for any other item, and for
    /// an app the system does not find.
    static func badge(for item: BarItem) -> NSImage? {
        guard let bundleID = AppCommandPresentation.badgeBundleID(for: item) else { return nil }
        return appIcon(bundleID: bundleID, size: BarTheme.appBadgeSize)
    }

    /// The icon of the app with `bundleID`, `size` points high (`BarTheme.appIconPointSize` unless a caller gives
    /// another size), in the app's own colours: not a template, so the bar's tint does not change it. Nil when the
    /// system does not find the app.
    static func appIcon(bundleID: String, size: CGFloat = BarTheme.appIconPointSize) -> NSImage? {
        let workspace = NSWorkspace.shared
        guard let url = workspace.urlForApplication(withBundleIdentifier: bundleID) else {
            return nil
        }
        let icon = workspace.icon(forFile: url.path)
        icon.size = NSSize(width: size, height: size)
        icon.isTemplate = false
        return icon
    }

    /// The More button that ends a page of an app view: an ellipsis at the width of its item. Its tooltip and its
    /// accessible name are its title, "More buttons, page 1 of 2". A press shows the next page, and the press is not
    /// counted, since it only turns the page.
    static func makeMoreView(item: BarItem, context: BarItemContext) -> BarButton {
        let symbol = SymbolImage.make(named: "ellipsis", description: item.title)
        let button = BarButton(title: "", symbol: symbol, width: item.width.preferred)
        button.tooltip = item.title
        button.setAccessibilityLabel(item.title)
        let onMore = context.onMore
        let onPress = context.onPress
        button.onPress = {
            onMore()
            onPress(.uncounted)
        }
        return button
    }

    /// The views of the pin button at the right end of a bar: an outline symbol on the normal button ground while
    /// the view on screen is a temporary view, and the filled symbol on that same ground when it is the main view.
    /// It has no title, only the symbol, at the width the layout reserves for the pin. Its words come from
    /// `PinLook`, and the bar is told of the press twice: once as the pin's own press and once as a press the
    /// auto-return does not count.
    static func makePinView(look: PinLook, context: BarItemContext) -> BarButton {
        let symbol = SymbolImage.make(
            named: look.isOn ? "pin.fill" : "pin", description: look.tooltip)
        let button = BarButton(title: "", symbol: symbol, width: ItemDefaults.pinWidth)
        // The pin does not call setOn. A toggle that is on fills blue; the pin keeps the normal ground in both states,
        // so its on state shows in the symbol alone. VoiceOver value and toggle subrole are set below.
        button.tooltip = look.tooltip
        button.setAccessibilityLabel(look.accessibilityLabel)
        button.setAccessibilityValue(look.accessibilityValue)
        button.setAccessibilitySubrole(.toggle)
        button.onPress = {
            context.onPin()
            context.onPress(.uncounted)
        }
        return button
    }
}
