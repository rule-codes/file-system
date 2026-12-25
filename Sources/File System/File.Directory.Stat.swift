import Kernel

extension File.Directory {

    public struct Stat: Sendable {

        public let path: File.Path

        @usableFromInline
        internal init(_ path: File.Path) {
            self.path = path
        }
    }
}

extension File.Directory.Stat {

    @inlinable
    public var exists: Bool {
        File.System.Stat.exists(at: path)
    }
}

extension File.Directory.Stat {

    public var available: UInt64 {
        get throws(Kernel.File.System.Stats.Error) {
            try Kernel.File.System.Stats.get(path: path.view).available
        }
    }
}

extension File.Directory {

    public var stat: Stat {
        Stat(path)
    }
}

extension File.Directory.Stat: Swift.Equatable {}
extension File.Directory.Stat: Swift.Hashable {}
