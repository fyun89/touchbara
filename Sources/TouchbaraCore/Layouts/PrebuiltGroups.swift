import Foundation

/// The two groups that ship with Touchbara. A new config and a set-aside config start with them
/// (`ConfigDocument.defaults`). Neither group holds a switch button: the bar draws the group switch itself when
/// there are two or more groups.
public enum PrebuiltGroups {
    /// Mac virtual key codes for F1 to F12 (HIToolbox Events.h, kVK_F1 to kVK_F12).
    static let functionKeyCodes: [UInt16] = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]

    /// Every prebuilt group, in menu order.
    public static let all: [BarGroup] = [functionKeys, mediaKeys]

    /// The prebuilt group with `id`, or nil when no prebuilt group has that id.
    public static func group(_ id: GroupID) -> BarGroup? {
        all.first { $0.id == id }
    }

    /// Function Keys: Esc and F1 to F12.
    public static let functionKeys = BarGroup(
        id: GroupID("function-keys")!, name: "Function Keys", symbol: "keyboard", items: functionKeyItems)

    /// Media Keys: previous, play, next, volume, mute, keep-awake, Safari and Calculator.
    public static let mediaKeys = BarGroup(
        id: GroupID("media-keys")!, name: "Media Keys", symbol: "music.note", items: mediaKeyItems)

    private static let functionKeyItems: [BarItem] = {
        var items = [BarItem(id: "esc", kind: .button(.keystroke(keyCode: 53, modifiers: [])), title: "Esc")]
        for (index, code) in functionKeyCodes.enumerated() {
            let title = "F\(index + 1)"
            let kind = ItemKind.button(.keystroke(keyCode: code, modifiers: []))
            items.append(BarItem(id: title.lowercased(), kind: kind, title: title))
        }
        return items
    }()

    private static let mediaKeyItems: [BarItem] = {
        var items: [BarItem] = []
        items.append(BarItem(id: "previous", kind: .button(.mediaKey(.previous)), symbol: "backward.fill"))
        items.append(BarItem(id: "play", kind: .button(.mediaKey(.playPause)), symbol: "playpause.fill"))
        items.append(BarItem(id: "next", kind: .button(.mediaKey(.next)), symbol: "forward.fill"))
        items.append(BarItem(id: "volume", kind: .slider(.outputVolume), symbol: "speaker.wave.2.fill"))
        items.append(
            BarItem(id: "mute", kind: .toggle(.outputMute), title: "Mute", symbol: "speaker.slash.fill"))
        items.append(
            BarItem(id: "keep-awake", kind: .toggle(.keepDisplayAwake), title: "Awake", symbol: "sun.max"))
        let safari = URL(string: "file:///Applications/Safari.app")!
        items.append(
            BarItem(id: "safari", kind: .button(.openURL(safari)), title: "Safari", symbol: "safari"))
        let calculator = URL(string: "file:///System/Applications/Calculator.app")!
        items.append(
            BarItem(id: "calculator", kind: .button(.openURL(calculator)), title: "Calc", symbol: "function"))
        return items
    }()
}
