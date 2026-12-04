import Binary
public import Kernel

extension File.System.Metadata {

    public struct Permissions: OptionSet, Sendable {
        public let rawValue: UInt16

        public init(rawValue: UInt16) {
            self.rawValue = rawValue
        }
    }
}

extension File.System.Metadata.Permissions {

    /// The owner's bits: `.owner.read`, `.owner.write`, `.owner.execute`, `.owner.all`.
    public static var owner: Class { Class(shift: 6) }

    /// The group's bits: `.group.read`, `.group.write`, `.group.execute`, `.group.all`.
    public static var group: Class { Class(shift: 3) }

    /// Everyone else's bits: `.other.read`, `.other.write`, `.other.execute`, `.other.all`.
    public static var other: Class { Class(shift: 0) }

    public static let setuid = Self(rawValue: 0o4000)
    public static let setgid = Self(rawValue: 0o2000)
    public static let sticky = Self(rawValue: 0o1000)

    /// The permissions a new file or directory gets: `.default.file`, `.default.directory`.
    public static var `default`: Default { Default() }

    public static let executable: Self = [
        .owner.all, .group.read, .group.execute, .other.read, .other.execute,
    ]
}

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
}

extension File.System.Metadata.Permissions {

    /// The permissions a new file or directory gets.
    public struct Default: Sendable {

        @usableFromInline
        internal init() {}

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
}

extension File.System.Metadata.Permissions {

    @available(*, deprecated, renamed: "owner.read")
    public static var ownerRead: Self { owner.read }
    @available(*, deprecated, renamed: "owner.write")
    public static var ownerWrite: Self { owner.write }
    @available(*, deprecated, renamed: "owner.execute")
    public static var ownerExecute: Self { owner.execute }

    @available(*, deprecated, renamed: "group.read")
    public static var groupRead: Self { group.read }
    @available(*, deprecated, renamed: "group.write")
    public static var groupWrite: Self { group.write }
    @available(*, deprecated, renamed: "group.execute")
    public static var groupExecute: Self { group.execute }

    @available(*, deprecated, renamed: "other.read")
    public static var otherRead: Self { other.read }
    @available(*, deprecated, renamed: "other.write")
    public static var otherWrite: Self { other.write }
    @available(*, deprecated, renamed: "other.execute")
    public static var otherExecute: Self { other.execute }

    @available(*, deprecated, renamed: "owner.all")
    public static var ownerAll: Self { owner.all }
    @available(*, deprecated, renamed: "group.all")
    public static var groupAll: Self { group.all }
    @available(*, deprecated, renamed: "other.all")
    public static var otherAll: Self { other.all }

    @available(*, deprecated, renamed: "default.file")
    public static var defaultFile: Self { `default`.file }
    @available(*, deprecated, renamed: "default.directory")
    public static var defaultDirectory: Self { `default`.directory }
}

extension File.System.Metadata.Permissions.Error {

    public var isNotFound: Bool {
        switch self {
        case .stat(let e):
            if case .platform(let p) = e, p.code.isNotFound { return true }
            return false

        case .chmod(let e):
            if case .path(.notFound) = e { return true }
            return false
        }
    }

    public var isPermissionDenied: Bool {
        switch self {
        case .stat(let e):
            if case .platform(let p) = e, p.code.isPermissionDenied { return true }
            return false

        case .chmod(let e):
            if case .permission(.denied) = e { return true }
            if case .permission(.notPermitted) = e { return true }
            return false
        }
    }

    public var isReadOnly: Bool {
        switch self {
        case .chmod(let e):
            if case .permission(.readOnlyFilesystem) = e { return true }
            return false

        default:
            return false
        }
    }
}

extension File.System.Metadata.Permissions {

    public init(at path: borrowing File.Path) throws(Self.Error) {

        do throws(Kernel.File.Stats.Error) {
            let stats = try Kernel.File.Stats.get(path: path.view)
            self.init(rawValue: stats.permissions.rawValue)
        } catch {
            throw .stat(error)
        }
    }
}

extension File.System.Metadata.Permissions {

    public static func set(
        _ permissions: Self,
        at path: borrowing File.Path
    ) throws(Self.Error) {
        #if os(Windows)

            return
        #else
            do throws(Kernel.File.Attributes.Error) {
                try Kernel.File.Attributes.set(
                    permissions.kernel,
                    at: path.view
                )
            } catch {
                throw .chmod(error)
            }
        #endif
    }
}

extension File.System.Metadata.Permissions.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .stat(let error):
            return "Stat failed: \(error)"

        case .chmod(let error):
            return "Chmod failed: \(error)"
        }
    }
}

extension File.System.Metadata.Permissions: Binary.Serializable {
    @inlinable
    public static func serialize<Buffer: RangeReplaceableCollection>(
        _ value: Self,
        into buffer: inout Buffer
    ) where Buffer.Element == Byte {
        let bits = value.rawValue
        buffer.append(contentsOf: bits.bytes())
    }
}

extension File.System.Metadata.Permissions {

    /// The same bits as the kernel's permissions.
    @inlinable
    public init(_ permissions: Kernel.File.Permissions) {
        self.init(rawValue: permissions.rawValue)
    }

    /// The same bits, as the kernel's permissions.
    @inlinable
    public var kernel: Kernel.File.Permissions {
        Kernel.File.Permissions(rawValue: rawValue)
    }
}
