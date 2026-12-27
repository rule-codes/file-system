import Kernel

extension File.Directory {

    public struct Entry: Sendable {

        public let name: File.Name

        public let parent: File.Path

        public let type: Kind

        public init(name: File.Name, parent: File.Path, type: Kind) {
            self.name = name
            self.parent = parent
            self.type = type
        }
    }
}

extension File.Directory.Entry {

    @inlinable
    public func path() throws(Path::Path.Component.Error) -> File.Path {
        parent / (try name.component())
    }

    @inlinable
    public var validPath: File.Path? {
        do throws(Path::Path.Component.Error) {
            return try path()
        } catch {
            return nil
        }
    }
}

extension File.Directory.Entry {

    internal init(_ entry: Kernel.Directory.Entry, parent: File.Path) {
        let name = File.Name(from: entry)
        self.init(name: name, parent: parent, type: entry.type.map(Kind.init) ?? Kind(lstat: parent / name.entryComponent))
    }
}

extension File.Directory.Entry: Swift.Equatable {}
extension File.Directory.Entry: Swift.Hashable {}
