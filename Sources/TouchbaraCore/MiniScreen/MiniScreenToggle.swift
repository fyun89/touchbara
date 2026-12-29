extension MiniScreenPreferences {
    /// The same preferences with the on or off setting flipped. The side, the width and the panel's
    /// shown state are kept, so saving the result writes all four values, with only the one changed.
    public func toggledEnabled() -> MiniScreenPreferences {
        var toggled = self
        toggled.isEnabled.toggle()
        return toggled
    }
}
