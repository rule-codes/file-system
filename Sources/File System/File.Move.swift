extension File {

    public struct Move: Sendable {

        public let path: File.Path

        @usableFromInline
        internal init(_ path: File.Path) {
            self.path = path
        }
    }
}

extension File.Move {

    @discardableResult
    @inlinable
    public func to(
        _ destination: File.Path,
        options: File.System.Move.Options = .init()
    ) throws(File.System.Move.Error) -> File {
        try File.System.Move.move(from: path, to: destination, options: options)
        return File(destination)
    }
}

extension File {

    public var move: Move {
        Move(path)
    }
}

extension File.Move: Swift.Equatable {}
extension File.Move: Swift.Hashable {}
