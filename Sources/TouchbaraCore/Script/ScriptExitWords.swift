/// The sentence a script's exit reports on the status menu. It names the button of the press that
/// started the run, so a late report still says which button it is about.
public enum ScriptExitWords {
    /// The sentence for the script of the button titled `title`, which exited with `exitCode`, or nil for a clean
    /// exit (0). A code of -1 is the spawner's mark for a stop by a signal or a failed wait, which the script did not
    /// choose, so it reads as a stop with no code. Any other code is shown as the script gave it.
    public static func sentence(title: String, exitCode: Int32) -> String? {
        let name = "\u{201C}\(title)\u{201D}"
        switch exitCode {
        case 0:
            return nil
        case -1:
            return "\(name) stopped unexpectedly."
        default:
            return "\(name) stopped with an error (code \(exitCode))."
        }
    }
}
