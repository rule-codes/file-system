import Kernel

extension File.System.Write.Atomic {

    public struct Preservation: OptionSet, Sendable {
        public let rawValue: UInt8

        public init(rawValue: UInt8) {
            self.rawValue = rawValue
        }
    }
}

extension File.System.Write.Atomic.Preservation {

    public static let permissions = Self(rawValue: 1 << 0)

    public static let timestamps = Self(rawValue: 1 << 1)

    /// Copies the replaced file's extended attributes to the new file (on Linux, those in the `user.` namespace).
    public static let extendedAttributes = Self(rawValue: 1 << 2)

    /// Copies the replaced file's POSIX ACLs to the new file. Supported on Linux only; elsewhere this option
    /// has no effect.
    public static let acls = Self(rawValue: 1 << 3)

    public static let all: Self = [
        .permissions, .timestamps, .extendedAttributes, .acls,
    ]
}
