public import Kernel

extension File.Directory.Walk {

    public struct Options: Sendable {

        public var maxDepth: Cardinal?

        public var followSymlinks: Bool

        public var includeHidden: Bool

        public var onUndecodable: @Sendable (Undecodable.Context) -> Undecodable.Policy

        public init(
            maxDepth: Cardinal? = nil,
            followSymlinks: Bool = false,
            includeHidden: Bool = true,
            onUndecodable: @escaping @Sendable (Undecodable.Context) -> Undecodable.Policy = { _ in
                .skip
            }
        ) {
            self.maxDepth = maxDepth
            self.followSymlinks = followSymlinks
            self.includeHidden = includeHidden
            self.onUndecodable = onUndecodable
        }
    }
}

extension File.Directory.Walk.Options {

    @available(
        *,
        deprecated,
        message: "rewrite: .init(maxDepth: $0.map { Cardinal(UInt(clamping: $0)) }, followSymlinks: $1, includeHidden: $2, onUndecodable: $3)"
    )
    @_disfavoredOverload
    public init<Depth: BinaryInteger>(
        maxDepth: Depth?,
        followSymlinks: Bool = false,
        includeHidden: Bool = true,
        onUndecodable: @escaping @Sendable (File.Directory.Walk.Undecodable.Context) -> File.Directory.Walk.Undecodable.Policy = { _ in
            .skip
        }
    ) {
        self.init(
            maxDepth: maxDepth.map { Cardinal(UInt(clamping: $0)) },
            followSymlinks: followSymlinks,
            includeHidden: includeHidden,
            onUndecodable: onUndecodable
        )
    }
}
