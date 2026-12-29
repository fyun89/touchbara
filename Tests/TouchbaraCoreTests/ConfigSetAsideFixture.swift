/// The sanitized old-format config. Its structure was taken from one read-only read of the real version 1
/// config: bar height, controls, functionKeys, media keys, toggles, a slider, keystroke buttons and
/// switchMode buttons. Every personal path was replaced with a placeholder: the two openURL file URLs became
/// https placeholders on example.com.
enum ConfigSetAsideFixture {
    static let oldFormatText = #"""
        {
          "barHeight" : 40,
          "controls" : [
            { "action" : { "key" : "previous", "type" : "mediaKey" }, "id" : "previous",
              "symbol" : "backward.fill", "type" : "button", "width" : 64 },
            { "action" : { "key" : "playPause", "type" : "mediaKey" }, "id" : "play",
              "symbol" : "playpause.fill", "type" : "button", "width" : 64 },
            { "action" : { "key" : "next", "type" : "mediaKey" }, "id" : "next",
              "symbol" : "forward.fill", "type" : "button", "width" : 64 },
            { "id" : "volume", "setting" : "outputVolume", "symbol" : "speaker.wave.2.fill",
              "type" : "slider", "width" : { "minimum" : 120, "preferred" : 240 } },
            { "id" : "mute", "setting" : "outputMute", "symbol" : "speaker.slash.fill",
              "title" : "Mute", "type" : "toggle", "width" : 64 },
            { "id" : "keep-awake", "setting" : "keepDisplayAwake", "symbol" : "sun.max",
              "title" : "Awake", "type" : "toggle", "width" : 64 },
            { "action" : { "type" : "openURL", "url" : "https://example.com/placeholder-one" },
              "id" : "safari", "symbol" : "safari", "title" : "Safari", "type" : "button", "width" : 64 },
            { "action" : { "type" : "openURL", "url" : "https://example.com/placeholder-two" },
              "id" : "calculator", "symbol" : "function", "title" : "Calc",
              "type" : "button", "width" : 64 },
            { "id" : "spacer", "type" : "spacer", "width" : 16 },
            { "action" : { "mode" : "functionKeys", "type" : "switchMode" }, "id" : "mode-switch",
              "symbol" : "switch.2", "title" : "F-keys", "type" : "button", "width" : 64 }
          ],
          "functionKeys" : [
            { "action" : { "keyCode" : 53, "modifiers" : [], "type" : "keystroke" }, "id" : "esc",
              "title" : "Esc", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 122, "modifiers" : [], "type" : "keystroke" }, "id" : "f1",
              "title" : "F1", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 120, "modifiers" : [], "type" : "keystroke" }, "id" : "f2",
              "title" : "F2", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 99, "modifiers" : [], "type" : "keystroke" }, "id" : "f3",
              "title" : "F3", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 118, "modifiers" : [], "type" : "keystroke" }, "id" : "f4",
              "title" : "F4", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 96, "modifiers" : [], "type" : "keystroke" }, "id" : "f5",
              "title" : "F5", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 97, "modifiers" : [], "type" : "keystroke" }, "id" : "f6",
              "title" : "F6", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 98, "modifiers" : [], "type" : "keystroke" }, "id" : "f7",
              "title" : "F7", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 100, "modifiers" : [], "type" : "keystroke" }, "id" : "f8",
              "title" : "F8", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 101, "modifiers" : [], "type" : "keystroke" }, "id" : "f9",
              "title" : "F9", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 109, "modifiers" : [], "type" : "keystroke" }, "id" : "f10",
              "title" : "F10", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 103, "modifiers" : [], "type" : "keystroke" }, "id" : "f11",
              "title" : "F11", "type" : "button", "width" : 64 },
            { "action" : { "keyCode" : 111, "modifiers" : [], "type" : "keystroke" }, "id" : "f12",
              "title" : "F12", "type" : "button", "width" : 64 },
            { "action" : { "mode" : "controls", "type" : "switchMode" }, "id" : "mode-switch",
              "symbol" : "switch.2", "title" : "Controls", "type" : "button", "width" : 64 }
          ]
        }
        """#
}
