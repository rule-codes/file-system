import Kernel

extension File.Directory.Contents {

    public struct Iterator: IteratorProtocol {
        internal let _stream: POSIX.Kernel.Directory.Stream
        internal var _finished: Bool = false
        internal var _lastError: POSIX.Kernel.Directory.Error? = nil

        internal init(stream: POSIX.Kernel.Directory.Stream) {
            self._stream = stream
        }
    }
}

extension File.Directory.Contents.Iterator {
    public mutating func next() -> File.Name? {
        guard !_finished else { return nil }

        do throws(POSIX.Kernel.Directory.Error) {
            guard let entry = try _stream.next() else {
                _finished = true
                return nil
            }

            if entry.isDotOrDotDot {
                return next()
            }

            return File.Name(from: entry)
        } catch {
            _finished = true
            _lastError = error
            return nil
        }
    }
}

extension File.Directory.Contents {

    public static func iterator(
        at directory: File.Directory
    ) throws(Self.Error) -> (iterator: Iterator, handle: Iterator.Handle) {
        let stream: POSIX.Kernel.Directory.Stream
        do throws(POSIX.Kernel.Directory.Error) {
            stream = try POSIX.Kernel.Directory.open(at: directory.path.view)
        } catch {
            throw mapKernelError(error, path: directory.path)
        }

        let handle = Iterator.Handle(stream: stream)
        return (Iterator(stream: stream), handle)
    }

    public static func close(_ handle: Iterator.Handle) {
        handle.stream.close()
    }

    public static func error(
        for iterator: Iterator,
        directory: File.Directory
    ) -> File.Directory.Contents.Error? {
        guard let kernelError = iterator._lastError else {
            return nil
        }
        return mapKernelReadError(kernelError, path: directory.path)
    }
}

extension File.Directory.Contents {

    private static func mapKernelReadError(
        _ error: POSIX.Kernel.Directory.Error,
        path: File.Path
    ) -> File.Directory.Contents.Error {
        switch error {
        case .io:
            return .readFailed(errno: 0, message: "I/O error during iteration")

        case .platform(let kernelError):
            let errno = kernelError.code.posix ?? Int32(kernelError.code.win32 ?? 0)
            return .readFailed(errno: errno, message: "\(kernelError)")

        default:
            return .readFailed(errno: 0, message: "\(error)")
        }
    }
}
