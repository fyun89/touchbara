extension BarViews {
    /// The group a view of this list stands for. A group id stands for itself. The app view is no group of the
    /// file, so it stands for `editGroup`, the global main group the Edit Bar works on, which keeps
    /// the Edit Bar on a real group.
    public func group(for id: GroupID) -> GroupID {
        id == GroupID.appView ? editGroup : id
    }
}
