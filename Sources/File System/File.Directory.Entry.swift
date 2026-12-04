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

    /// The entry's path, or `nil` when its name is not valid in the platform's encoding.
    @inlinable
    public var validPath: File.Path? {
        do throws(Path::Path.Component.Error) {
            return try path()
        } catch {
            return nil
        }
    }

    @available(*, deprecated, renamed: "validPath")
    @inlinable
    public var pathIfValid: File.Path? {
        validPath
    }
}
