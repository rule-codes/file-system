public import Kernel

extension File.System.Read {

    public enum Range {}
}

extension File.System.Read.Range {

    public static func bytes(
        at path: borrowing File.Path,
        from offset: POSIX.Kernel.File.Offset,
        count: POSIX.Kernel.File.Size
    ) throws(Self.Error) -> [Byte] {
        let count = Int(count.underlying)
        guard count > 0 else { return [] }

        var descriptor: POSIX.Kernel.Descriptor = .invalid
        do throws(POSIX.Kernel.File.Open.Error) {
            descriptor = try POSIX.Kernel.File.Open.open(path: path.view, mode: .read, permissions: POSIX.Kernel.File.Permissions(rawValue: 0), options: [])
        } catch {
            throw .open(error)
        }

        let buffer = UnsafeMutableRawBufferPointer.allocate(byteCount: count, alignment: 1)
        defer { unsafe buffer.deallocate() }

        var total = 0
        while total < count {
            let slice = unsafe UnsafeMutableRawBufferPointer(rebasing: buffer[total...])
            do throws(POSIX.Kernel.IO.Read.Error) {
                let read = try unsafe POSIX.Kernel.IO.Read.pread(
                    descriptor,
                    into: slice,
                    at: POSIX.Kernel.File.Offset(offset.underlying + Int64(total))
                )
                guard read > 0 else { break }
                total += Int(clamping: read)
            } catch {

                #if !os(Windows)
                    if case .platform(let kernelError) = error,
                        kernelError.code == Error::Error.Code.EINTR
                    {
                        continue
                    }
                #endif
                throw .read(error)
            }
        }

        let typed = unsafe buffer.bindMemory(to: Byte.self)
        return unsafe Array(UnsafeBufferPointer<Byte>(start: typed.baseAddress, count: total))
    }
}
