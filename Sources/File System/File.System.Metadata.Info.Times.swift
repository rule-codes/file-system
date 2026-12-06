public import Kernel

extension File.System.Metadata.Info {

    /// The three times a file system keeps for a file.
    public struct Times: Sendable {

        /// When the file's data was last read (`st_atime`).
        public let access: Time.Instant

        /// When the file's data was last written (`st_mtime`).
        public let modification: Time.Instant

        /// When the file's data or metadata last changed (`st_ctime`).
        public let change: Time.Instant

        public init(access: Time.Instant, modification: Time.Instant, change: Time.Instant) {
            self.access = access
            self.modification = modification
            self.change = change
        }
    }
}
