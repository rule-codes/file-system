extension File.System.Delete {

    /// What a delete does with the contents of a directory.
    public enum Contents: Sendable, Equatable, Hashable {

        /// The contents are kept: only an empty directory is deleted, and a directory that holds
        /// anything is an error.
        case kept

        /// The contents are deleted first, depth first, and then the directory.
        case deleted
    }
}
