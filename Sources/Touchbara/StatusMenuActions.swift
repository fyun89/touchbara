import TouchbaraCore

/// What the status menu can do. The coordinator implements it.
protocol StatusMenuActions: AnyObject {
    func selectGroup(_ id: GroupID)
    func startEditing()
    func finishEditing()
    func openSettings()
    func toggleNudger()
    func toggleMiniScreen()
    func openConfigFolder()
    func openAccessibilitySettings()
    func openScreenRecordingSettings()
    func quit()
    func checkForUpdates()
}
