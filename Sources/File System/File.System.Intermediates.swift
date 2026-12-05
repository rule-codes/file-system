extension File.System {

    /// What a write or a create does when a directory above its path is missing.
    public enum Intermediates: Sendable, Equatable, Hashable {

        /// Every directory above the path must exist already; a missing one is an error.
        case required

        /// The missing directories above the path are created first, as `mkdir -p` creates them.
        case created
    }
}
