import TouchbaraCore

/// What the Settings tabs and the button sheet take from the script side: the switch and the state of a
/// file. Only `setSwitch` and `approve` change anything, and each is called from a user action on the
/// main actor.
protocol ScriptSettingsHost: AnyObject {
    /// The switch in local preferences. It is off until the user turns it on through the confirmation alert.
    var isSwitchOn: Bool { get }

    /// Sets the switch, called after the alert said Turn On, or for a change to off, which acts at once.
    func setSwitch(_ isOn: Bool)

    /// The state of the file at `path` with the switch ignored, from its facts without a hash, as the sheet shows it. A
    /// file that cannot run keeps its note and its disabled OK while script buttons are off.
    func fileState(forPath path: String) -> ScriptState

    /// Add or OK for a Run Script button at `path`: records the approval of the file as it is now. Nil when
    /// nothing was recorded, which includes `isStillWanted` being false once the read ends (a Cancel during the read).
    func approve(
        type: ButtonType, path: String, isStillWanted: @escaping @MainActor () -> Bool,
        completion: @escaping @MainActor (ScriptApproval?) -> Void
    )
}
