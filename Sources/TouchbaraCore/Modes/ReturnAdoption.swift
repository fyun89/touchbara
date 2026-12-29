/// What a change of the bar's return settings does to the running config, which is the config the bar and
/// the menu run with: the seconds and the clicks of the change are put on it, and nothing else moves. It
/// follows the rule of `DefaultGroupAdoption`: a change the owner took reaches the run, and any other answer
/// leaves the run as it was. Pure, and it never reads or writes config.json.
public enum ReturnAdoption: Sendable {
    /// The running config after the return settings of `policy` were set, which is that config with `returnSeconds`
    /// and `returnClicks` as its only changes.
    ///
    /// A change the owner took is the change of the run too, so both answers that reached the run act here, as
    /// `ConfigUpdateOutcome.reachedRun` says: `.written`, which reached the file, and `.heldInMemory`, which the owner
    /// keeps for this run only. `.refused` and `.unchanged` are no change the owner took, so the running config comes
    /// back as it went in.
    ///
    /// Every other field of `running` is untouched, the groups, the main view, the take-over, the height and the kept
    /// keys alike, so the run keeps its own content whether or not the owner's document has it. The owner's subscriber
    /// still adopts every write that reached the file, so what the file holds reaches the run in its own right, and
    /// this adoption carries the two settings alone.
    ///
    /// - Parameters:
    ///   - running: the config the bar runs with, which holds what the owner's document does not.
    ///   - policy: the seconds and the clicks that the change set.
    ///   - outcome: what the owner did with that change.
    public static func running(
        _ running: ConfigDocument, policy: ReturnPolicy, outcome: ConfigUpdateOutcome
    ) -> ConfigDocument {
        guard outcome.reachedRun else { return running }
        var adopted = running
        adopted.returnSeconds = policy.seconds
        adopted.returnClicks = policy.clicks
        return adopted
    }
}
