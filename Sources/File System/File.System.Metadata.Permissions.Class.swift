extension File.System.Metadata.Permissions {

    public struct Class: Sendable, Equatable, Hashable {

        @usableFromInline
        internal let shift: UInt16

        @usableFromInline
        internal init(shift: UInt16) {
            self.shift = shift
        }
    }
}

extension File.System.Metadata.Permissions.Class {

    @inlinable
    public var read: File.System.Metadata.Permissions { .init(rawValue: 0o4 << shift) }

    @inlinable
    public var write: File.System.Metadata.Permissions { .init(rawValue: 0o2 << shift) }

    @inlinable
    public var execute: File.System.Metadata.Permissions { .init(rawValue: 0o1 << shift) }

    @inlinable
    public var all: File.System.Metadata.Permissions { .init(rawValue: 0o7 << shift) }
}
