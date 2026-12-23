@_spi(Syscall) public import Kernel
import Kernel_File

extension File {

    public struct Descriptor: ~Copyable, Sendable {
        @usableFromInline
        internal var _descriptor: Kernel.Descriptor

        @usableFromInline
        internal init(__unchecked descriptor: consuming Kernel.Descriptor) {
            self._descriptor = descriptor
        }
    }
}

extension File.Descriptor {

    @inlinable
    public var kernel: Kernel.Descriptor {
        _read { yield _descriptor }
    }

    @inlinable
    public var isValid: Bool {
        _descriptor.isValid
    }
}

extension File.Descriptor {

    public static func open(
        _ path: borrowing File.Path,
        mode: Kernel.File.Open.Mode,
        permissions: Kernel.File.Permissions = Kernel.File.Permissions(rawValue: 0o644),
        options: Kernel.File.Open.Options = [.execClose]
    ) throws(Kernel.File.Open.Error) -> File.Descriptor {

        var descriptor: Kernel.Descriptor = .invalid
        descriptor = try Kernel.File.Open.open(path: path.view, mode: mode, permissions: permissions, options: options)
        return File.Descriptor(__unchecked: descriptor)
    }

    public consuming func close() throws(Kernel.Close.Error) {
        try Kernel.Close.close(_descriptor)
    }
}

extension File.Descriptor: Swift.Equatable {}
extension File.Descriptor: Swift.Hashable {}
