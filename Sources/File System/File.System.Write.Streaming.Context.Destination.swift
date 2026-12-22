extension File.System.Write.Streaming.Context {

    public struct Destination: Sendable {

        public let temporary: File.Path?

        public let resolved: File.Path

        public let parent: File.Path

        public init(temporary: File.Path?, resolved: File.Path, parent: File.Path) {
            self.temporary = temporary
            self.resolved = resolved
            self.parent = parent
        }
    }
}

extension File.System.Write.Streaming.Context.Destination: Swift.Equatable {}
extension File.System.Write.Streaming.Context.Destination: Swift.Hashable {}
