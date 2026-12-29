import Testing

@testable import TouchbaraCore

/// The Herdr name of each key the app command buttons press, and the lookup of what Herdr's keys file
/// says a key does. The lookup reads the file's global section only, and it accepts a command only when
/// the command table holds it.
@Suite("Herdr key map")
struct HerdrKeyMapTests {
    /// Input: the key codes and modifiers of the five Herdr chords: key code 30 with command, 48 with
    /// control, 11 with command, 2 with command, and 2 with command and shift. Expected: "cmd-]",
    /// "ctrl-tab", "cmd-b", "cmd-d" and "cmd-shift-d". Why: the keys file is read by these names, so each
    /// chord must give Herdr's own name for its key.
    @Test("the five Herdr chords give the names Herdr uses")
    func fiveChordsGiveHerdrNames() {
        #expect(HerdrKeyMap.keyName(keyCode: 30, modifiers: [.command]) == "cmd-]")
        #expect(HerdrKeyMap.keyName(keyCode: 48, modifiers: [.control]) == "ctrl-tab")
        #expect(HerdrKeyMap.keyName(keyCode: 11, modifiers: [.command]) == "cmd-b")
        #expect(HerdrKeyMap.keyName(keyCode: 2, modifiers: [.command]) == "cmd-d")
        #expect(HerdrKeyMap.keyName(keyCode: 2, modifiers: [.command, .shift]) == "cmd-shift-d")
    }

    /// Input: the preset chord of each command button in the table, read from the preset. Expected: the
    /// name built from each chord is that row's shipped key. Why: the table and the presets name the same
    /// keys, so a button never looks up a key that its own press does not send.
    @Test("the names built from the preset chords are the table's shipped keys")
    func presetChordsMatchShippedKeys() throws {
        for row in AppCommandTable.rows {
            let entry = try #require(AppPresets.button(id: row.buttonID))
            guard case .button(.keystroke(let keyCode, let modifiers)) = entry.item.kind else {
                Issue.record("\(row.buttonID) does not press a key")
                continue
            }
            #expect(HerdrKeyMap.keyName(keyCode: keyCode, modifiers: modifiers) == row.shippedKey)
        }
    }

    /// Input: key code 2 with command and option, and key code 0 (the letter A, which no Herdr command
    /// uses) with command. Expected: no name for either. Why: Herdr's name for option is not known here, so
    /// a chord with option is never read as the same key without it, and a key outside the five has no
    /// name.
    @Test("a chord with option, or a key that the five do not use, has no name")
    func unknownChordsHaveNoName() {
        #expect(HerdrKeyMap.keyName(keyCode: 2, modifiers: [.command, .option]) == nil)
        #expect(HerdrKeyMap.keyName(keyCode: 0, modifiers: [.command]) == nil)
    }

    /// Input: a keys file whose global section maps cmd-d to "pane.split:down", the command of Split Down.
    /// Expected: the answer is that command. Why: a user who remaps a key to another command in the table
    /// changes what the button does, as Herdr's own key does.
    @Test("a key mapped to a command in the table gives that command")
    func remappedCommandInTableIsTheCommand() {
        let text = #"{"global":{"cmd-d":"pane.split:down"},"terminal":{}}"#
        #expect(HerdrKeyMap.lookup(keyName: "cmd-d", in: text) == .command("pane.split:down"))
    }

    /// Input: for each command row of the table, a keys file that maps the row's shipped key to the row's
    /// command. Expected: each answer is that command. Why: every command the table holds is accepted, so
    /// the set the lookup accepts is exactly the table's commands.
    @Test("every command the table holds is accepted from the file")
    func everyTableCommandIsAccepted() throws {
        for row in AppCommandTable.rows {
            let command = try #require(row.arguments.last)
            let text = #"{"global":{"\#(row.shippedKey)":"\#(command)"}}"#
            #expect(HerdrKeyMap.lookup(keyName: row.shippedKey, in: text) == .command(command))
        }
    }

    /// Input: a keys file that maps cmd-d to "agent.prev", a command the table does not hold. Expected:
    /// outsideSet with that value. Why: a command outside the table is never run, so the button is not
    /// offered for it.
    @Test("a command the table does not hold is reported as outside the set")
    func commandOutsideTableIsOutsideSet() {
        let text = #"{"global":{"cmd-d":"agent.prev"}}"#
        #expect(HerdrKeyMap.lookup(keyName: "cmd-d", in: text) == .outsideSet("agent.prev"))
    }

    /// Input: keys files that map cmd-d to the text "send:hi", to "terminal", to an object, and to a
    /// number. Expected: notACommand for each. Why: text sent to a pane, a terminal, and a value that is not
    /// a command name are not commands, so the button is not offered for them.
    @Test("text, terminal, object and number values are not commands")
    func nonCommandValuesAreNotCommands() {
        let values = [#""send:hi""#, #""terminal""#, #"{"command":"pane.split:down"}"#, "5"]
        for value in values {
            let text = #"{"global":{"cmd-d":\#(value)}}"#
            #expect(HerdrKeyMap.lookup(keyName: "cmd-d", in: text) == .notACommand, "value \(value)")
        }
    }

    /// Input: keys files that map cmd-d to the empty text, to a space, to a tab, and to a space, a newline
    /// and a space. Expected: notACommand for each. Why: a key the user empties or blanks runs nothing, so
    /// it is not a command and its button is not offered. It is not the shipped default, because the user's
    /// own file wins over Herdr's default.
    @Test("an empty or blank value is not a command")
    func emptyOrBlankValuesAreNotCommands() {
        let texts = [
            #"{"global":{"cmd-d":""}}"#,
            #"{"global":{"cmd-d":" "}}"#,
            #"{"global":{"cmd-d":"\t"}}"#,
            #"{"global":{"cmd-d":" \n "}}"#
        ]
        for text in texts {
            #expect(HerdrKeyMap.lookup(keyName: "cmd-d", in: text) == .notACommand, "text \(text)")
        }
    }

    /// Input: no text (a missing or unreadable file), invalid JSON, a top level array, a global section
    /// that is not an object, a file with no global section, and a file whose only mapping is in the
    /// terminal section. Expected: shippedDefault for each. Why: without a usable answer the table's own
    /// command runs, as Herdr's shipped key does.
    @Test("a missing, invalid or unusable keys file gives the shipped default")
    func unusableFilesGiveShippedDefault() {
        let texts: [String?] = [
            nil,
            #"{"global":"#,
            #"["cmd-d"]"#,
            #"{"global":"pane.split:down"}"#,
            #"{"other":{"cmd-d":"pane.split:down"}}"#,
            #"{"terminal":{"cmd-d":"pane.split:right"}}"#
        ]
        for text in texts {
            #expect(
                HerdrKeyMap.lookup(keyName: "cmd-d", in: text) == .shippedDefault, "text \(text ?? "nil")")
        }
    }

    /// Input: a keys file whose global section maps cmd-b only, looked up for cmd-d. Expected:
    /// shippedDefault. Why: a key the file does not map keeps the command Herdr ships for it.
    @Test("a key the global section does not map gives the shipped default")
    func unmappedKeyGivesShippedDefault() {
        let text = #"{"global":{"cmd-b":"layout.toggle:sidebar"}}"#
        #expect(HerdrKeyMap.lookup(keyName: "cmd-d", in: text) == .shippedDefault)
    }
}
