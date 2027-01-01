import AppKit
import TouchbaraCore

/// The problem block of the status menu: the two permissions, what the config has to say, the buttons that go to a
/// group that is gone, the notice of the last edit, the items that do not fit, and the problems of the run, each as
/// one line. The lines come from Core's `StatusProblemEntries`, so the block is empty when the run has nothing to
/// report and the menu shows no empty block and no empty separator.
enum ProblemsMenuSection: StatusMenuSection {
    /// The look of a note: the menu's own font, in the colour of a control that cannot be used.
    private static let noteAttributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.menuFont(ofSize: 0), .foregroundColor: NSColor.disabledControlTextColor
    ]

    /// One row per problem line, in the order of `StatusProblemEntries`, and no row at all when there are no
    /// lines.
    static func items(
        snapshot: StatusSnapshot, router: MenuRouter, actions: StatusMenuActions
    ) -> [NSMenuItem] {
        let entries = StatusProblemEntries.make(problemInput(snapshot))
        return entries.map { problemItem($0, router: router, actions: actions) }
    }

    /// What the menu knows about this run, from the snapshot.
    private static func problemInput(_ snapshot: StatusSnapshot) -> StatusProblemInput {
        StatusProblemInput(
            accessibilityGranted: snapshot.accessibilityGranted,
            screenRecordingGranted: snapshot.screenRecordingGranted,
            configNote: snapshot.configNote, configProblem: snapshot.configProblem,
            configWarnings: snapshot.configWarnings, missingSwitchTargets: snapshot.missingSwitchTargets,
            editNotice: snapshot.editNotice, droppedItems: snapshot.droppedItems,
            problems: snapshot.problems)
    }

    /// One line of the problem block. A missing permission is a row, marked as a warning, that opens the settings
    /// which grant it; a note is a line of text that cannot be chosen.
    private static func problemItem(
        _ entry: StatusProblemEntry, router: MenuRouter, actions: StatusMenuActions
    ) -> NSMenuItem {
        switch entry.kind {
        case .openAccessibility:
            return StatusMenuBuilder.command(MenuWarning.marked(entry.text), router: router) {
                actions.openAccessibilitySettings()
            }
        case .openScreenRecording:
            return StatusMenuBuilder.command(MenuWarning.marked(entry.text), router: router) {
                actions.openScreenRecordingSettings()
            }
        case .note:
            return noteItem(entry.text)
        }
    }

    /// A line of text that cannot be chosen, wrapped so that it stays within the width of the menu's own
    /// lines. A line that did not fit keeps its whole text in its tooltip, so nothing of it is lost.
    private static func noteItem(_ text: String) -> NSMenuItem {
        let wrapped = MenuLines.wrap(text)
        let item = StatusMenuBuilder.label(wrapped.text)
        if wrapped.isTruncated {
            item.toolTip = text
        }
        if wrapped.lines.count > 1 {
            item.attributedTitle = NSAttributedString(string: wrapped.text, attributes: noteAttributes)
        }
        return item
    }
}
