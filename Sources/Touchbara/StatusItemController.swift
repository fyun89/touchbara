import AppKit

/// The menu bar icon. The menu is rebuilt each time it opens, so its items always match the current state.
final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let router = MenuRouter()
    private let snapshot: () -> StatusSnapshot
    private let actions: StatusMenuActions

    init(snapshot: @escaping () -> StatusSnapshot, actions: StatusMenuActions) {
        self.snapshot = snapshot
        self.actions = actions
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        statusItem.button?.image = StatusItemController.menuBarImage()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        StatusMenuBuilder.fill(menu, snapshot: snapshot(), router: router, actions: actions)
    }

    /// The menu bar glyph from the app bundle: a template image of 20 by 18 points. Without the resource
    /// (for example under `swift run`), the keyboard symbol stands in.
    private static func menuBarImage() -> NSImage? {
        guard let url = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "svg"),
            let glyph = NSImage(contentsOf: url)
        else {
            return SymbolImage.make(named: "keyboard", description: "Touchbara")
        }
        glyph.size = NSSize(width: 20, height: 18)
        glyph.isTemplate = true
        glyph.accessibilityDescription = "Touchbara"
        return glyph
    }
}
