import AppKit

/// One block of status menu rows. `StatusMenuBuilder` adds the sections in order and puts a separator before a
/// block that starts a new one, so a lane adds its rows in its own section file and never in another lane's.
protocol StatusMenuSection {
    /// False for a section whose rows continue the block above without a separator.
    static var startsNewBlock: Bool { get }
    /// The rows of the section, in the order they are shown, and empty when the section has nothing to show.
    static func items(
        snapshot: StatusSnapshot, router: MenuRouter, actions: StatusMenuActions
    ) -> [NSMenuItem]
}

extension StatusMenuSection {
    /// True: the rows of this section are separated from the rows above them.
    static var startsNewBlock: Bool {
        true
    }
}
