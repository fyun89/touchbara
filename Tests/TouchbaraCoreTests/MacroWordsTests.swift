import Foundation
import Testing

@testable import TouchbaraCore

/// The words the macro buttons show, in one home: the cuts of a typed text, the step summaries, the detail and the
/// tooltip of a button, the counts and captions of the sheet, and the sentences of the bar. The Functions rows, the
/// sheet and the bar read the same words, so a sentence is written once and tested once.
@Suite("Macro button words")
struct MacroWordsTests {
    /// Input: the four cut lengths. Expected: 24 for a fill-in title and a step summary, 30 for a Functions row, 60 for
    /// a text tooltip and 80 for the step list of a steps tooltip. Why: each surface shows its own length, and the
    /// lengths are named once so no surface keeps a private copy.
    @Test("the cut lengths are 24, 30, 60 and 80, one named length for each surface")
    func cutLengths() {
        #expect(MacroWords.fillInCut == 24)
        #expect(MacroWords.detailCut == 30)
        #expect(MacroWords.tooltipTextCut == 60)
        #expect(MacroWords.tooltipStepsCut == 80)
    }

    /// Input: a text of exactly 30 characters, one of 31, and a short text, each cut at 30. Expected: the 30 characters
    /// come back whole, the 31 are cut to 30 with an ellipsis, and the short text is whole. Why: an ellipsis marks only
    /// a cut that removes text, so a text that fits is never marked.
    @Test("a cut keeps a text that fits whole and marks only a cut that removes text")
    func cutMarksOnlyRemovedText() {
        let atLimit = String(repeating: "a", count: 30)
        let overLimit = String(repeating: "a", count: 31)
        #expect(MacroWords.cut(atLimit, to: MacroWords.detailCut) == atLimit)
        #expect(MacroWords.cut(overLimit, to: MacroWords.detailCut) == atLimit + "…")
        #expect(MacroWords.cut("short", to: MacroWords.detailCut) == "short")
    }

    /// Input: a typed text of 31 characters, and the short text "Approve". Expected: the row reads "Types “" then the
    /// first 30 characters, an ellipsis and the closing quote, and the short text reads "Types “Approve”". Why: the row
    /// is the words a user reads to learn what a button types.
    @Test("a typed text in a Functions row is named by its first 30 characters")
    func typedDetailIsCutAt30() {
        let long = String(repeating: "a", count: 31)
        #expect(MacroWords.typedDetail(long) == "Types “" + String(repeating: "a", count: 30) + "…”")
        #expect(MacroWords.typedDetail("Approve") == "Types “Approve”")
    }

    /// Input: a Run Steps button with one step, and one with four steps. Expected: "Runs 1 step" and "Runs 4 steps".
    /// Why: the count reads in the singular for one step, so the row never says "1 steps".
    @Test("a Run Steps row counts its steps, in the singular for one")
    func stepsDetailCountsSteps() {
        #expect(MacroWords.stepsDetail(count: 1) == "Runs 1 step")
        #expect(MacroWords.stepsDetail(count: 4) == "Runs 4 steps")
    }

    /// Input: a typed text of 61 characters, the short text "Approve" with Return set, and the same without Return.
    /// Expected: the long text is cut to 60 characters with an ellipsis; "Approve" reads "Types “Approve” and presses
    /// Return" with Return set and "Types “Approve”" without it. Why: the tooltip says what the press types, and says
    /// that Return is pressed only when it is.
    @Test("a typed text tooltip is cut at 60 characters and says when Return is pressed")
    func typedTooltipIsCutAt60() {
        let long = String(repeating: "b", count: 61)
        #expect(
            MacroWords.typedTooltip(long, pressReturn: false)
                == "Types “" + String(repeating: "b", count: 60) + "…”")
        #expect(MacroWords.typedTooltip("Approve", pressReturn: true) == "Types “Approve” and presses Return")
        #expect(MacroWords.typedTooltip("Approve", pressReturn: false) == "Types “Approve”")
    }

    /// Input: two steps, Press ⇧⌘P and a 0.3 second wait, then nine waits. Expected: the first reads "Runs 2 steps:
    /// Press ⇧⌘P, Wait 0.3 s"; the nine waits read "Runs 9 steps: " followed by their summaries cut to 80 characters
    /// and an ellipsis; one wait reads "Runs 1 step: Wait 0.3 s". Why: the tooltip lists what the button runs, in the
    /// words of the steps list, and its list is cut so a long run keeps one line.
    @Test("a Run Steps tooltip lists the steps and cuts the list at 80 characters")
    func stepsTooltipListsAndCuts() {
        let two: [MacroStep] = [
            .keystroke(keyCode: 35, modifiers: [.shift, .command]), .wait(milliseconds: 300)
        ]
        #expect(MacroWords.stepsTooltip(two) == "Runs 2 steps: Press ⇧⌘P, Wait 0.3 s")
        let nine = Array(repeating: MacroStep.wait(milliseconds: 300), count: 9)
        let list = Array(repeating: "Wait 0.3 s", count: 9).joined(separator: ", ")
        #expect(MacroWords.stepsTooltip(nine) == "Runs 9 steps: " + String(list.prefix(80)) + "…")
        #expect(MacroWords.stepsTooltip([.wait(milliseconds: 300)]) == "Runs 1 step: Wait 0.3 s")
    }

    /// Input: a keystroke Press ⇧⌘P, a typed text of 25 characters, the app Safari, the web address with www, and a
    /// wait of 1.5 seconds. Expected: "Press ⇧⌘P", a typed text cut to 24 characters with an ellipsis, "Open Safari",
    /// "Open github.com" and "Wait 1.5 s". Why: each step is named the same way in the steps list and in a tooltip.
    @Test("each step is named in the words of the steps list")
    func stepSummaries() throws {
        let safari = URL(fileURLWithPath: "/Applications/Safari.app")
        let github = try #require(URL(string: "https://www.github.com"))
        #expect(MacroWords.stepSummary(.keystroke(keyCode: 35, modifiers: [.shift, .command])) == "Press ⇧⌘P")
        let long = String(repeating: "a", count: 25)
        #expect(
            MacroWords.stepSummary(.typeText(long)) == "Type “" + String(repeating: "a", count: 24) + "…”")
        #expect(MacroWords.stepSummary(.openURL(safari)) == "Open Safari")
        #expect(MacroWords.stepSummary(.openURL(github)) == "Open github.com")
        #expect(MacroWords.stepSummary(.wait(milliseconds: 1_500)) == "Wait 1.5 s")
    }

    /// Input: the step number 2 and the note "a Wait step holds 100 to 5000 milliseconds". Expected: "Step 2: a Wait
    /// step holds 100 to 5000 milliseconds". Why: a note names the step it belongs to, in the steps list's numbering.
    @Test("a step note names its step by number")
    func stepNoteNamesTheStep() {
        #expect(
            MacroWords.stepNote(number: 2, note: "a Wait step holds 100 to 5000 milliseconds")
                == "Step 2: a Wait step holds 100 to 5000 milliseconds")
    }

    /// Input: the counts 20, 200, 2,000 and 1,234,567. Expected: "20", "200", "2,000" and "1,234,567". Why: the limit
    /// reads with a thousands comma, as the sheet's count does, whatever the locale of the Mac.
    @Test("a character count groups its thousands with a comma")
    func characterCountGroupsThousands() {
        #expect(MacroWords.characterCount(20) == "20")
        #expect(MacroWords.characterCount(200) == "200")
        #expect(MacroWords.characterCount(2_000) == "2,000")
        #expect(MacroWords.characterCount(1_234_567) == "1,234,567")
    }

    /// Input: the typed text limit as the code holds it, and the sentences built from it. Expected: the count reads
    /// "86 of" followed by the limit, and the over-limit note reads "The text holds at most" followed by the limit and
    /// "characters.", with the limit written as `characterCount` writes it. Why: the words follow the limit constant,
    /// so a change of the limit changes the sheet's words with it and no literal is left to drift.
    @Test("the typed text count and its over-limit note are built from the limit constant")
    func limitSentencesUseTheConstant() {
        let limit = MacroWords.characterCount(BarAction.typeTextLimit)
        #expect(MacroWords.typedCount(86) == "86 of " + limit)
        #expect(MacroWords.typedLimitNote.contains(limit))
        #expect(MacroWords.typedLimitNote == "The text holds at most " + limit + " characters.")
    }

    /// Input: four steps in the Run Steps count. Expected: "4 of 20", where 20 is the most steps a Run Steps button
    /// holds. Why: the count shows how many steps are left before the limit.
    @Test("the step count is out of the most steps a Run Steps button holds")
    func stepCountIsOutOf20() {
        #expect(MacroWords.stepCount(4) == "4 of 20")
    }

    /// Input: the sheet's captions, its empty-steps line and its untypable-character note. Expected: each reads
    /// exactly as the approved sentence reads, with its own period and apostrophe. Why: these are the
    /// words the user reads in the sheet, so each one is pinned.
    @Test("the sheet's captions, empty line and note read as the approved sentences")
    func sheetSentences() {
        #expect(MacroWords.typedCaption == "Typed into the app in front, as if you typed it.")
        #expect(MacroWords.plainTextCaption == "Saved as plain text in config.json. Don't save passwords.")
        #expect(MacroWords.stepsCaption == "Runs the steps in order in the app in front.")
        #expect(MacroWords.stopsCaption == "Stops if another app comes to the front.")
        #expect(MacroWords.noStepsLine == "Add a step with +.")
        #expect(MacroWords.untypableNote == "The text holds a character that can't be typed.")
    }

    /// Input: the four refusal sentences of the bar, and the words for a Run Steps button that runs only from the bar.
    /// Expected: each reads exactly as the approved sentence reads, and the typing refusals name the reason, never the
    /// text. Why: a refused press says why it did nothing, in words the user can act on.
    @Test("the bar's refusal sentences name the reason and read as approved")
    func refusalSentences() {
        #expect(MacroWords.touchbaraInFront == "Not typed: Touchbara is in front.")
        #expect(
            MacroWords.secureInputRefusal == "Not typed: a password field or Secure Keyboard Entry is on.")
        #expect(MacroWords.unknownAppRefusal == "Not typed: the app in front can't be named.")
        #expect(MacroWords.anotherMacroRunning == "Another macro is running.")
        #expect(MacroWords.runsOnlyFromBar == "Macros run only from the bar")
    }

    /// Input: the approval sentence, and the sentence for a button that works in one app and in two. Expected: the
    /// approval sentence reads as approved, "Works only in Visual Studio Code." for one app, and "Works only in Safari,
    /// Chrome." for two. Why: a dimmed button says why it does nothing, and names the apps it works in.
    @Test("a dimmed macro names its apps, and an unapproved one asks for OK")
    func dimmedSentences() {
        #expect(MacroWords.notApproved == "Open this button in Settings and press OK to allow it.")
        #expect(MacroWords.worksOnly(in: ["Visual Studio Code"]) == "Works only in Visual Studio Code.")
        #expect(MacroWords.worksOnly(in: ["Safari", "Chrome"]) == "Works only in Safari, Chrome.")
    }

    /// Input: step 2 of 4 running, and a button titled "Review" stopped for each reason, and stopped for Safari not
    /// opening. Expected: "Running, step 2 of 4", then each stopped sentence with the title in curly quotes. Why: the
    /// status line and the accessible value say what stopped, and which button it was.
    @Test("the running words and the stopped sentences name the button by its title")
    func runningAndStoppedSentences() {
        #expect(MacroWords.running(step: 2, of: 4) == "Running, step 2 of 4")
        #expect(
            MacroWords.stoppedByApp(title: "Review") == "“Review” stopped: another app came to the front.")
        #expect(
            MacroWords.stoppedByPasswordField(title: "Review")
                == "“Review” stopped: a password field is active.")
        #expect(
            MacroWords.stoppedAppDidNotOpen(title: "Review", app: "Safari")
                == "“Review” stopped: Safari did not open.")
        #expect(MacroWords.stoppedByPress(title: "Review") == "“Review” stopped.")
    }

    /// Input: the approval sentence of the macro words, and the tooltip a script button shows for a file that is not
    /// approved yet. Expected: the two are the same sentence. Why: both buttons say the same thing when a user has not
    /// approved them, so the sentence is kept in step and no copy drifts.
    @Test("the approval sentence is the one a script button shows")
    func notApprovedIsTheScriptSentence() {
        #expect(ScriptState.notApproved.tooltip == MacroWords.notApproved)
    }
}
