public import Kernel

extension File.Directory.Walk.Undecodable {

    public struct Context: Sendable {

        public let parent: File.Path

        public let name: File.Name

        public let type: File.Directory.Entry.Kind

        public let depth: Cardinal

        public init(
            parent: File.Path,
            name: File.Name,
            type: File.Directory.Entry.Kind,
            depth: Cardinal
        ) {
            self.parent = parent
            self.name = name
            self.type = type
            self.depth = depth
        }
    }
}

extension File.Directory.Walk.Undecodable.Context {

    @available(
        *,
        deprecated,
        message: "rewrite: .init(parent: $0, name: $1, type: $2, depth: Cardinal(UInt(clamping: $3)))"
    )
    @_disfavoredOverload
    public init<Depth: BinaryInteger>(
        parent: File.Path,
        name: File.Name,
        type: File.Directory.Entry.Kind,
        depth: Depth
    ) {
        self.init(parent: parent, name: name, type: type, depth: Cardinal(UInt(clamping: depth)))
    }
}
