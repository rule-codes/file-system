public import Kernel

extension File {

    public struct Handle: ~Copyable, Sendable {

        @usableFromInline
        internal var _descriptor: File.Descriptor

        public let mode: POSIX.Kernel.File.Open.Mode

        public let path: File.Path

        @usableFromInline
        internal init(
            descriptor: consuming File.Descriptor,
            mode: POSIX.Kernel.File.Open.Mode,
            path: File.Path
        ) {
            self._descriptor = descriptor
            self.mode = mode
            self.path = path
        }
    }
}

extension File.Handle {

    @inlinable
    public static func open(
        _ path: borrowing File.Path,
        mode: POSIX.Kernel.File.Open.Mode,
        options: POSIX.Kernel.File.Open.Options = [.execClose]
    ) throws(POSIX.Kernel.File.Open.Error) -> File.Handle {
        let descriptor = try File.Descriptor.open(path, mode: mode, options: options)
        return File.Handle(descriptor: descriptor, mode: mode, path: copy path)
    }

    @inlinable
    public mutating func read(count: Cardinal) throws(POSIX.Kernel.IO.Read.Error) -> [Byte] {
        guard count > .zero else { return [] }

        let rawBuffer = UnsafeMutableRawBufferPointer.allocate(byteCount: Int(clamping: count), alignment: 1)
        defer { unsafe rawBuffer.deallocate() }

        let bytesRead = try unsafe POSIX.Kernel.IO.Read.read(
            _descriptor.kernel,
            into: rawBuffer
        )

        return unsafe Array(UnsafeRawBufferPointer(start: rawBuffer.baseAddress, count: Int(clamping: bytesRead)))
            .map(Byte.init(bitPattern:))
    }

    @inlinable
    public mutating func read(
        into span: inout Swift.MutableSpan<Byte>
    ) throws(POSIX.Kernel.IO.Read.Error) -> Cardinal {
        guard !span.isEmpty else { return .zero }
        return try POSIX.Kernel.IO.Read.read(_descriptor.kernel, into: &span)
    }

    @inlinable
    public mutating func write(_ bytes: borrowing Swift.Span<Byte>) throws(File.Handle.Error) {
        if bytes.count == 0 { return }
        try bytes.withUnsafeBytes {
            (rawBuffer: UnsafeRawBufferPointer) throws(File.Handle.Error) in
            try unsafe writeAll(rawBuffer)
        }
    }

    @inlinable
    mutating func writeAll(
        _ buffer: UnsafeRawBufferPointer
    ) throws(File.Handle.Error) {
        var totalWritten = 0
        while totalWritten < buffer.count {
            let remaining = unsafe UnsafeRawBufferPointer(rebasing: buffer[totalWritten...])
            let written: Int
            do throws(POSIX.Kernel.IO.Write.Error) {
                written = Int(
                    clamping: try unsafe POSIX.Kernel.IO.Write.write(
                        _descriptor.kernel,
                        from: remaining
                    )
                )
            } catch {
                throw .write(error)
            }
            totalWritten = try Self.advance(
                totalWritten: totalWritten,
                by: written,
                expected: buffer.count
            )
        }
    }

    @usableFromInline
    package mutating func pwrite(
        _ buffer: UnsafeRawBufferPointer,
        at offset: Int64
    ) throws(POSIX.Kernel.IO.Write.Error) -> Int {
        guard unsafe !buffer.isEmpty else { return 0 }

        do throws(POSIX.Kernel.IO.Write.Error) {
            return Int(
                clamping: try unsafe POSIX.Kernel.IO.Write.pwrite(
                    _descriptor.kernel,
                    from: buffer,
                    at: POSIX.Kernel.File.Offset(offset)
                )
            )
        } catch let error {

            #if !os(Windows)
                if case .platform(let p) = error, p.code == .ESPIPE, offset == 0 {
                    return Int(
                        clamping: try unsafe POSIX.Kernel.IO.Write.write(
                            _descriptor.kernel,
                            from: buffer
                        )
                    )
                }
            #endif
            throw error
        }
    }

    @usableFromInline
    package mutating func pwrite(
        all buffer: UnsafeRawBufferPointer,
        at offset: Int64
    ) throws(File.Handle.Error) {
        guard unsafe !buffer.isEmpty else { return }

        var totalWritten = 0
        var currentOffset = offset

        while totalWritten < buffer.count {
            let remaining = unsafe UnsafeRawBufferPointer(rebasing: buffer[totalWritten...])
            let written: Int
            do throws(POSIX.Kernel.IO.Write.Error) {
                written = try unsafe pwrite(remaining, at: currentOffset)
            } catch {
                throw .write(error)
            }
            totalWritten = try Self.advance(
                totalWritten: totalWritten,
                by: written,
                expected: buffer.count
            )
            currentOffset += Int64(written)
        }
    }

    @discardableResult
    @inlinable
    public mutating func seek(
        to offset: Int64,
        from whence: POSIX.Kernel.File.Seek.Whence = .start
    ) throws(POSIX.Kernel.File.Seek.Error) -> Int64 {
        try POSIX.Kernel.File.Seek.seek(
            _descriptor.kernel,
            offset: offset,
            whence: whence
        )
    }

    @inlinable
    public mutating func sync() throws(POSIX.Kernel.File.Flush.Error) {
        try POSIX.Kernel.File.Flush.flush(_descriptor.kernel)
    }

    @inlinable
    public consuming func close() throws(POSIX.Kernel.Close.Error) {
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
    public mutating func position() throws(POSIX.Kernel.File.Seek.Error) -> Int64 {
        try seek(to: 0, from: .current)
    }

    @discardableResult
    @inlinable
    public mutating func rewind() throws(POSIX.Kernel.File.Seek.Error) -> Int64 {
        try seek(to: 0, from: .start)
    }

}
