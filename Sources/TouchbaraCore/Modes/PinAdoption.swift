/// What a pin press does to the running config, which is the config the bar and the menu run with: the
/// pin the owner took is put on it, and nothing else moves. A pin press used to replace the running
/// config with the owner's document whole, so content only the running config held, a group a hand
/// added to config.json after launch for one, left the bar with it. Pure, and no reader of the file:
/// it answers from the operation and the outcome the owner gave, and never reads or writes
/// config.json.
public enum PinAdoption: Sendable {
    /// The running config after a pin for `appKey`: that config with the operation the owner reported
    /// applied to that app's entry, and nothing else.
    ///
    /// A pin the owner took is the pin of the run too, so both answers that reached the run act here:
    /// `.written`, which reached the file, and `.heldInMemory`, which the owner keeps for this run only.
    /// `.refused` and `.unchanged` are no pin the owner took, so the running config comes back as it
    /// went in.
    ///
    /// Every other field of `running` is untouched, the groups, the unused items, the height, the
    /// appearance, the return seconds and clicks, the kept keys and the bar's own views alike, so the
    /// run keeps its own content whether or not the owner's document has it. The owner's subscriber
    /// still adopts every write that reached the file, so what the file holds reaches the run in its
    /// own right, and this is the one app's entry alone.
    ///
    /// - Parameters:
    ///   - running: the config the bar runs with, which holds what the owner's document does not.
    ///   - appKey: the bundle id of the app the pin was made for.
    ///   - operation: the operation the writer decided on the owner's document for that app's entry.
    ///   - outcome: what the owner did with the pin.
    public static func running(
        _ running: ConfigDocument, appKey: String,
        operation: AppChoiceOperation, outcome: ConfigUpdateOutcome
    ) -> ConfigDocument {
        guard outcome.reachedRun else { return running }
        var adopted = running
        operation.apply(to: &adopted, bundleID: appKey)
        return adopted
    }

    /// The running config after a batch of app choices: each app's operation in `operations` is applied to that
    /// app's entry, and nothing else moves. An outcome that did not reach the run leaves the config as it went
    /// in, as it does for one pin.
    ///
    /// - Parameters:
    ///   - running: the config the bar runs with, which holds what the owner's document does not.
    ///   - operations: the operation the writer decided for each app of the batch, by bundle id.
    ///   - outcome: what the owner did with the batch.
    public static func running(
        _ running: ConfigDocument, operations: [String: AppChoiceOperation], outcome: ConfigUpdateOutcome
    ) -> ConfigDocument {
        guard outcome.reachedRun else { return running }
        var adopted = running
        for (appKey, operation) in operations {
            operation.apply(to: &adopted, bundleID: appKey)
        }
        return adopted
    }
}
