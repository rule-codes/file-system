public import Kernel

extension File.Directory.Walk {

    public struct Options: Sendable {

        public var depth: Cardinal?

        public var followSymlinks: Bool

        public var includeHidden: Bool

        public var onUndecodable: @Sendable (Undecodable.Context) -> Undecodable.Policy

        public init(
            depth: Cardinal? = nil,
            followSymlinks: Bool = false,
            includeHidden: Bool = true,
            onUndecodable: @escaping @Sendable (Undecodable.Context) -> Undecodable.Policy = { _ in
                .skip
            }
        ) {
            self.depth = depth
            self.followSymlinks = followSymlinks
            self.includeHidden = includeHidden
            self.onUndecodable = onUndecodable
        }
    }
}
