import Foundation
import Testing

@testable import TouchbaraCore

/// AppleScript is refused by its file name and by its first line. The name is refused when its
/// last extension is `.scpt`, `.scptd` or `.applescript` in any letter case. The first line is refused when
/// it is a `#!` line that names `osascript` as the interpreter. Nothing else about a file decides it.
@Suite("AppleScript files, by name and by first line")
struct ScriptRuleAppleScriptTests {
    /// Input: each AppleScript name, with a shell first line. Expected: AppleScript. Why: the name refuses the
    /// file whatever its contents, and the letter case of the extension does not matter.
    @Test(
        "an AppleScript extension is refused in any letter case",
        arguments: ["deploy.scpt", "deploy.scptd", "deploy.applescript", "DEPLOY.SCPT", "Deploy.AppleScript"])
    func appleScriptExtensionIsRefused(name: String) {
        #expect(ScriptRule.isAppleScript(path: "/scripts/\(name)", firstLine: "#!/bin/sh"))
    }

    /// Input: "deploy.scpt" (control), then "deploy.scpt.sh", "deploy.sh" and "scpt", each with a shell first
    /// line. Expected: the control is AppleScript and the others are not. Why: only the last extension decides
    /// the name, so a shell script whose name mentions AppleScript is not refused by its name.
    @Test("a name that only mentions an AppleScript extension is not AppleScript")
    func nameThatMentionsAppleScriptIsNotRefused() {
        let control = ScriptRule.isAppleScript(path: "/scripts/deploy.scpt", firstLine: "#!/bin/sh")
        #expect(control, "the control must be AppleScript")
        for name in ["deploy.scpt.sh", "deploy.sh", "scpt"] {
            let refused = ScriptRule.isAppleScript(path: "/scripts/\(name)", firstLine: "#!/bin/sh")
            #expect(refused == false, "'\(name)' is not AppleScript")
        }
    }

    /// Input: the first lines "#!/usr/bin/osascript", "#! /usr/bin/env osascript" and
    /// "#!/usr/bin/env -S osascript -l JavaScript", each on a file with no extension. Expected: AppleScript.
    /// Why: a first line that runs the file under osascript is refused, however the interpreter is written.
    @Test(
        "a #! line that names osascript is refused",
        arguments: [
            "#!/usr/bin/osascript", "#! /usr/bin/env osascript", "#!/usr/bin/env -S osascript -l JavaScript"
        ])
    func shebangNamingOsascriptIsRefused(line: String) {
        #expect(ScriptRule.isAppleScript(path: "/scripts/deploy", firstLine: line))
    }

    /// Input: the first lines "#!/bin/sh", "#!/usr/bin/env python3", "#!/bin/zsh -f" and
    /// "#!/usr/bin/osascriptx", each on a file with no extension (control: "#!/usr/bin/osascript"). Expected:
    /// the control is AppleScript and the others are not. Why: another interpreter, or a word that only begins
    /// with osascript, does not make a file AppleScript.
    @Test("other #! lines are not AppleScript")
    func otherShebangLinesAreNotRefused() {
        let control = ScriptRule.isAppleScript(path: "/scripts/deploy", firstLine: "#!/usr/bin/osascript")
        #expect(control, "the control must be AppleScript")
        for line in ["#!/bin/sh", "#!/usr/bin/env python3", "#!/bin/zsh -f", "#!/usr/bin/osascriptx"] {
            let refused = ScriptRule.isAppleScript(path: "/scripts/deploy", firstLine: line)
            #expect(refused == false, "'\(line)' is not AppleScript")
        }
    }

    /// Input: the first lines "osascript -e 'beep'" and "# osascript", and no first line at all (a compiled
    /// tool), on files with no extension (control: "#!/usr/bin/osascript"). Expected: the control is
    /// AppleScript and the others are not. Why: only a #! line on the first line names the interpreter. The
    /// word on another line, or a file with no text first line, is not refused by its contents.
    @Test("osascript outside a first-line #! does not make a file AppleScript")
    func osascriptOutsideShebangIsNotRefused() {
        let control = ScriptRule.isAppleScript(path: "/scripts/deploy", firstLine: "#!/usr/bin/osascript")
        #expect(control, "the control must be AppleScript")
        for line in ["osascript -e 'beep'", "# osascript"] {
            let refused = ScriptRule.isAppleScript(path: "/scripts/deploy", firstLine: line)
            #expect(refused == false, "'\(line)' is not AppleScript")
        }
        let tool = ScriptRule.isAppleScript(path: "/scripts/tool", firstLine: nil)
        #expect(tool == false, "a compiled tool with no text first line is not AppleScript")
    }
}
