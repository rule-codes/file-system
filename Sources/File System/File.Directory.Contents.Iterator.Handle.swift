import Kernel

extension File.Directory.Contents.Iterator {

    /// Owns the directory stream of an iterator, and closes it when the last reference goes.
    // swift-linter:disable:next unchecked sendable without reason
    // REASON: `Kernel.Directory.Stream` is a class that is not `Sendable`. The handle never reads the stream:
    // it only closes it, from `close(_:)` or from `deinit`, and the iterator that reads it is not `Sendable`,
    // so the stream is read and closed by the one owner of the iterator and its handle.
    public final class Handle: @unchecked Sendable {
        internal let stream: Kernel.Directory.Stream

        internal init(stream: Kernel.Directory.Stream) {
            self.stream = stream
        }

        deinit {
            stream.close()
        }
    }
}

extension File.Directory.Contents {

    @available(*, deprecated, renamed: "Iterator.Handle")
    public typealias IteratorHandle = Iterator.Handle
}
