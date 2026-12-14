import Binary
import Either
public import Kernel

extension File.System.Read {

    public enum Full {}
}

extension File.System.Read.Full {

    public static func read<R, E: Swift.Error>(
        from path: borrowing File.Path,
        body: (Swift.Span<Byte>) throws(E) -> R
    ) throws(Either<File.System.Read.Full.Error, E>) -> R {

        var descriptor: POSIX.Kernel.Descriptor = .invalid
        do throws(POSIX.Kernel.File.Open.Error) {
            descriptor = try POSIX.Kernel.File.Open.open(path: path.view, mode: .read, permissions: POSIX.Kernel.File.Permissions(rawValue: 0), options: [])
        } catch {
            if case .platform = error {
                let found: POSIX.Kernel.File.Stats?
                do throws(POSIX.Kernel.File.Stats.Error) {
                    found = try POSIX.Kernel.File.Stats.get(path: path.view)
                } catch {
                    found = nil
                }
                if case .directory = found?.type {
                    throw .left(.isDirectory(copy path))
                }
            }
            throw .left(.open(error))
        }

        let stats: POSIX.Kernel.File.Stats
        do throws(POSIX.Kernel.File.Stats.Error) {
            stats = try POSIX.Kernel.File.Stats.get(descriptor: descriptor)
        } catch {
            throw .left(.stat(error))
        }

        if case .directory = stats.type {
            throw .left(.isDirectory(copy path))
        }

        let fileSize = Int(stats.size.underlying)

        if fileSize == 0 {
            let empty: [Byte] = []
            do throws(E) {
                return try body(empty.span)
            } catch {
                throw .right(error)
            }
        }

        let buffer: [Byte]
        do throws(POSIX.Kernel.IO.Read.Error) {
            buffer = try readAll(descriptor: descriptor, size: fileSize)
        } catch {
            throw .left(.read(error))
        }

        do throws(E) {
            return try body(buffer.span)
        } catch {
            throw .right(error)
        }
    }

}

extension File.System.Read.Full {

    private static func readAll(
        descriptor: borrowing POSIX.Kernel.Descriptor,
        size: Int
    ) throws(POSIX.Kernel.IO.Read.Error) -> [Byte] {
        let buffer = UnsafeMutableRawBufferPointer.allocate(byteCount: size, alignment: 1)
        defer { unsafe buffer.deallocate() }

        var totalRead = 0
        while totalRead < size {
            let slice = unsafe UnsafeMutableRawBufferPointer(rebasing: buffer[totalRead...])
            do throws(POSIX.Kernel.IO.Read.Error) {
                let bytesRead = try unsafe POSIX.Kernel.IO.Read.pread(
                    descriptor,
                    into: slice,
                    at: POSIX.Kernel.File.Offset(Int64(totalRead))
                )
                guard bytesRead > 0 else { break }
                totalRead += Int(clamping: bytesRead)
            } catch {

                #if !os(Windows)
                    if case .platform(let kernelError) = error,
                        kernelError.code == Error::Error.Code.EINTR
                    {
                        continue
                    }
                #endif
                throw error
            }
        }

        let typedBuf = unsafe buffer.bindMemory(to: Byte.self)
        return unsafe Array(
            UnsafeBufferPointer<Byte>(start: typedBuf.baseAddress, count: totalRead)
        )
    }
}

extension File.System.Read.Full.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .open(let error):
            return "Open failed: \(error)"

        case .stat(let error):
            return "Stat failed: \(error)"

        case .read(let error):
            return "Read failed: \(error)"

        case .isDirectory(let path):
            return "Is a directory: \(path)"
        }
    }
}

extension File.System.Read.Full {

    public static func bytes(at path: borrowing File.Path) throws(Error) -> [Byte] {
        do throws(Either<Error, Never>) {
            return try read(from: path) { span in span.withUnsafeBufferPointer { unsafe [Byte]($0) } }
        } catch {
            switch error {
            case .left(let error): throw error
            case .right(let never): switch never {}
            }
        }
    }
}
