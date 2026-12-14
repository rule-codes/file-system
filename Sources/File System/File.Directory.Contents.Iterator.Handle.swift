import Kernel

extension File.Directory.Contents.Iterator {

    // swift-linter:disable:next unchecked sendable without reason
    // REASON: `Kernel.Directory.Stream` is a class that is not `Sendable`. The handle never reads the stream:
    // it only closes it, from `close(_:)` or from `deinit`, and the iterator that reads it is not `Sendable`,
    // so the stream is read and closed by the one owner of the iterator and its handle.
    public final class Handle: @unchecked Sendable {
        internal let stream: POSIX.Kernel.Directory.Stream

        internal init(stream: POSIX.Kernel.Directory.Stream) {
            self.stream = stream
        }

        deinit {
            stream.close()
        }
    }
}
