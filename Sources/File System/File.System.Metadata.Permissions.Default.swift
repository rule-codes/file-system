extension File.System.Metadata.Permissions {

    /// The permissions a new file or directory gets.
    public struct Default: Sendable {

        @usableFromInline
        internal init() {}
    }
}

extension File.System.Metadata.Permissions.Default {

    /// `rw-r--r--` (`0o644`).
    @inlinable
    public var file: File.System.Metadata.Permissions {
        [.owner.read, .owner.write, .group.read, .other.read]
    }

    /// `rwxr-xr-x` (`0o755`).
    @inlinable
    public var directory: File.System.Metadata.Permissions {
        [.owner.all, .group.read, .group.execute, .other.read, .other.execute]
    }
}
