extension File.System.Metadata.Permissions {

    /// One of the three classes POSIX gives a file's permission bits: its owner, its group, and everyone
    /// else. Each holds a read, a write and an execute bit.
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

    /// The class's read bit.
    @inlinable
    public var read: File.System.Metadata.Permissions { .init(rawValue: 0o4 << shift) }

    /// The class's write bit.
    @inlinable
    public var write: File.System.Metadata.Permissions { .init(rawValue: 0o2 << shift) }

    /// The class's execute bit: search, for a directory.
    @inlinable
    public var execute: File.System.Metadata.Permissions { .init(rawValue: 0o1 << shift) }

    /// The class's read, write and execute bits.
    @inlinable
    public var all: File.System.Metadata.Permissions { .init(rawValue: 0o7 << shift) }
}
