extension File.System.Link {

    /// Whether an operation on a path that names a symbolic link acts on the link or on its target.
    public enum Resolution: Sendable, Equatable, Hashable {

        /// The link is followed: the operation acts on the file it points to (`stat`).
        case followed

        /// The link is not followed: the operation acts on the link itself (`lstat`).
        case unfollowed
    }
}
