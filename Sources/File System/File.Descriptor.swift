@_spi(Syscall) public import Kernel

extension File {

    public struct Descriptor: ~Copyable, Sendable {
        @usableFromInline
        internal var _descriptor: POSIX.Kernel.Descriptor

        @usableFromInline
        internal init(__unchecked descriptor: consuming POSIX.Kernel.Descriptor) {
            self._descriptor = descriptor
        }

    }
}

extension File.Descriptor {

    @inlinable
    public var kernel: POSIX.Kernel.Descriptor {
        _read { yield _descriptor }
    }

    #if os(Windows)

        public var rawValue: Windows.Kernel.Descriptor.RawValue {
            _descriptor._rawValue
        }
    #else

        public var rawValue: Int32 {
            _descriptor._rawValue
        }
    #endif

    @inlinable
    public var isValid: Bool {
        _descriptor.isValid
    }
}

extension File.Descriptor {

    public static func open(
        _ path: borrowing File.Path,
        mode: POSIX.Kernel.File.Open.Mode,
        options: POSIX.Kernel.File.Open.Options = [.execClose]
    ) throws(POSIX.Kernel.File.Open.Error) -> File.Descriptor {

        var descriptor: POSIX.Kernel.Descriptor = .invalid
        descriptor = try POSIX.Kernel.File.Open.open(path: path.view, mode: mode, permissions: POSIX.Kernel.File.Permissions(rawValue: 0o644), options: options)
        return File.Descriptor(__unchecked: descriptor)
    }

    public consuming func close() throws(POSIX.Kernel.Close.Error) {
        try POSIX.Kernel.Close.close(_descriptor)
    }

    public init(
        duplicating other: borrowing File.Descriptor
    ) throws(POSIX.Kernel.Descriptor.Duplicate.Error) {
        let newDescriptor = try POSIX.Kernel.Descriptor.Duplicate.duplicate(other._descriptor)
        self.init(__unchecked: newDescriptor)
    }
}
