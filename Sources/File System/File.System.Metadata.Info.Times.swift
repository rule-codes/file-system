public import Kernel

extension File.System.Metadata.Info {

    /// The three times a file system keeps for a file.
    public struct Times: Sendable {

        /// When the file's data was last read (`st_atime`).
        public let access: Kernel.Time

        /// When the file's data was last written (`st_mtime`).
        public let modification: Kernel.Time

        /// When the file's data or metadata last changed (`st_ctime`).
        public let change: Kernel.Time

        public init(access: Kernel.Time, modification: Kernel.Time, change: Kernel.Time) {
            self.access = access
            self.modification = modification
            self.change = change
        }
    }
}
