extension File.System.Write.Streaming.Context {

    /// The paths of a streaming write.
    public struct Destination: Sendable {

        /// The temporary file an atomic write writes before it renames it, or `nil` for a direct write.
        public let temporary: File.Path?

        /// The path the write ends at, with its links resolved.
        public let resolved: File.Path

        /// The directory that holds ``resolved``.
        public let parent: File.Path

        public init(temporary: File.Path?, resolved: File.Path, parent: File.Path) {
            self.temporary = temporary
            self.resolved = resolved
            self.parent = parent
        }
    }
}
