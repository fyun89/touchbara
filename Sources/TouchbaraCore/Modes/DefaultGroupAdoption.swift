/// What a Default Group change does to the running config, which is the config the bar and the menu
/// run with: the change the owner took is put on it and nothing else moves. The running config holds
/// what the owner's document does not, such as a group a hand added to config.json after launch, so
/// the change is applied to it and the document is never copied over it. Pure, and no reader of the
/// file.
public enum DefaultGroupAdoption: Sendable {
    /// The running config after a Default Group change: that config with the operation the owner
    /// reported applied to it.
    ///
    /// A change the owner took is the change of the run too, so both answers that reached the run act
    /// here: `.written`, which reached the file, and `.heldInMemory`, which the owner keeps for this
    /// run only. `.refused` and `.unchanged` are no change the owner took, so the running config comes
    /// back as it went in.
    ///
    /// - Parameters:
    ///   - running: the config the bar runs with, which holds what the owner's document does not.
    ///   - operation: the change the writer decided on the owner's document.
    ///   - outcome: what the owner did with the change.
    public static func running(
        _ running: ConfigDocument, operation: DefaultGroupOperation, outcome: ConfigUpdateOutcome
    ) -> ConfigDocument {
        guard outcome.reachedRun else { return running }
        var adopted = running
        operation.apply(to: &adopted)
        return adopted
    }
}
