public import Kernel
import Kernel_File

extension File {

    public struct Handle: ~Copyable, Sendable {

        @usableFromInline
        internal var _descriptor: File.Descriptor

        public let mode: Kernel.File.Open.Mode

        public let path: File.Path

        @usableFromInline
        internal init(
            descriptor: consuming File.Descriptor,
            mode: Kernel.File.Open.Mode,
            path: File.Path
        ) {
            self._descriptor = descriptor
            self.mode = mode
            self.path = path
        }
    }
}

extension File.Handle {

    @usableFromInline
    internal static var transfer: Int { 0x7FFF_F000 }

    @inlinable
    public static func open(
        _ path: borrowing File.Path,
        mode: Kernel.File.Open.Mode,
        permissions: Kernel.File.Permissions = Kernel.File.Permissions(rawValue: 0o644),
        options: Kernel.File.Open.Options = [.execClose]
    ) throws(Kernel.File.Open.Error) -> File.Handle {
        let descriptor = try File.Descriptor.open(path, mode: mode, permissions: permissions, options: options)
        return File.Handle(descriptor: descriptor, mode: mode, path: copy path)
    }

    @inlinable
    public mutating func read(count: Cardinal) throws(Kernel.IO.Read.Error) -> [Byte] {
        guard count > .zero else { return [] }

        return try [Byte](capacity: max(0, min(Int(clamping: count), Self.transfer))) { output throws(Kernel.IO.Read.Error) in
            _ = try Kernel.IO.Read.read(_descriptor.kernel, into: &output)
        }
    }

    @inlinable
    public mutating func read(
        into span: inout Swift.MutableSpan<Byte>
    ) throws(Kernel.IO.Read.Error) -> Cardinal {
        guard !span.isEmpty else { return .zero }
        return try Kernel.IO.Read.read(_descriptor.kernel, into: &span)
    }

    @inlinable
    public mutating func write(_ bytes: borrowing Swift.Span<Byte>) throws(File.Handle.Error) {
        var totalWritten = 0
        while totalWritten < bytes.count {
            let written: Int
            do throws(Kernel.IO.Write.Error) {
                written = Int(clamping: try Kernel.IO.Write.write(_descriptor.kernel, from: bytes.extracting(totalWritten...)))
            } catch {
                throw .write(error)
            }
            totalWritten = try Self.advance(
                totalWritten: totalWritten,
                by: written,
                expected: bytes.count
            )
        }
    }

    @discardableResult
    @inlinable
    public mutating func seek(
        to offset: Int64,
        from whence: Kernel.File.Seek.Whence = .start
    ) throws(Kernel.File.Seek.Error) -> Int64 {
        try Kernel.File.Seek.seek(
            _descriptor.kernel,
            offset: offset,
            whence: whence
        )
    }

    @inlinable
    public mutating func sync() throws(Kernel.File.Flush.Error) {
        try Kernel.File.Flush.flush(_descriptor.kernel)
    }

    @inlinable
    public consuming func close() throws(Kernel.Close.Error) {
        try _descriptor.close()
    }
}

extension File.Handle {

    @inlinable
    public var isValid: Bool {
        _descriptor.isValid
    }
}

extension File.Handle {

    @inlinable
    public mutating func position() throws(Kernel.File.Seek.Error) -> Int64 {
        try seek(to: 0, from: .current)
    }

    @discardableResult
    @inlinable
    public mutating func rewind() throws(Kernel.File.Seek.Error) -> Int64 {
        try seek(to: 0, from: .start)
    }

}

extension File.Handle: Swift.Equatable {}
extension File.Handle: Swift.Hashable {}
