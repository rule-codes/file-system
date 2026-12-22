extension File.Directory {

    public struct Delete: Sendable {

        public let path: File.Path

        @usableFromInline
        internal init(_ path: File.Path) {
            self.path = path
        }
    }
}

extension File.Directory.Delete {

    @inlinable
    public func recursive() throws(File.System.Delete.Error) {
        try File.System.Delete.delete(at: path, contents: .deleted)
    }
}

extension File.Directory {

    public var delete: Delete {
        Delete(path)
    }
}

#if Threads
    public import Either
    public import Kernel
    public import Thread

    extension File.Directory.Delete {

        @inlinable
        public func recursive(on pool: Thread.Pool) async throws(Either<Thread.Pool.Error, File.System.Delete.Error>) {
            let path = self.path
            try await pool.run { () throws(File.System.Delete.Error) in
                try File.System.Delete.delete(at: path, contents: .deleted)
            }
        }
    }
#endif

extension File.Directory.Delete: Swift.Equatable {}
extension File.Directory.Delete: Swift.Hashable {}
