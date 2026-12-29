import CoreGraphics
import TouchbaraCore

/// Reads the displays that are active now from Core Graphics, and picks the bar's display with `BuiltInDisplayRule`.
/// Nothing is kept between calls: the list changes when the lid opens or closes and when a display is mirrored, so each
/// call reads it again.
public enum ActiveDisplayReader {
    /// The displays that are active now, in the order the system gives them. Empty when the system gives no list.
    public static func activeDisplays() -> [ActiveDisplay] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        let capacity = count
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(capacity))
        var returned: UInt32 = 0
        guard CGGetActiveDisplayList(capacity, &ids, &returned) == .success else { return [] }
        return ids.prefix(Int(returned)).map(display(for:))
    }

    /// The display the bar is drawn on, or nil when there is none: the built-in display is not active, as with the lid
    /// closed, or it is mirrored.
    public static func barDisplay() -> ActiveDisplay? {
        BuiltInDisplayRule.barDisplay(in: activeDisplays())
    }

    /// The facts about one display that the rule needs, read from Core Graphics.
    private static func display(for id: CGDirectDisplayID) -> ActiveDisplay {
        ActiveDisplay(
            id: id,
            isBuiltIn: CGDisplayIsBuiltin(id) != 0,
            frame: CGDisplayBounds(id),
            isMirrored: CGDisplayIsInMirrorSet(id) != 0,
            isMain: CGDisplayIsMain(id) != 0)
    }
}
