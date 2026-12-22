extension File.System.Metadata.Permissions {

    public struct Default: Sendable {

        @usableFromInline
        internal init() {}
    }
}

extension File.System.Metadata.Permissions.Default {

    @inlinable
    public var file: File.System.Metadata.Permissions {
        [.owner.read, .owner.write, .group.read, .other.read]
    }

    @inlinable
    public var directory: File.System.Metadata.Permissions {
        [.owner.all, .group.read, .group.execute, .other.read, .other.execute]
    }
}

extension File.System.Metadata.Permissions.Default: Swift.Equatable {}
extension File.System.Metadata.Permissions.Default: Swift.Hashable {}
