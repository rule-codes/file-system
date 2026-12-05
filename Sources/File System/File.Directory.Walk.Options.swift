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

extension File.Directory.Walk.Options {

    @available(*, deprecated, renamed: "depth")
    public var maxDepth: Cardinal? {
        get { depth }
        set { depth = newValue }
    }

    @available(*, deprecated, renamed: "init(depth:followSymlinks:includeHidden:onUndecodable:)")
    public init(
        maxDepth: Cardinal?,
        followSymlinks: Bool = false,
        includeHidden: Bool = true,
        onUndecodable: @escaping @Sendable (File.Directory.Walk.Undecodable.Context) -> File.Directory.Walk.Undecodable.Policy = { _ in
            .skip
        }
    ) {
        self.init(
            depth: maxDepth,
            followSymlinks: followSymlinks,
            includeHidden: includeHidden,
            onUndecodable: onUndecodable
        )
    }

    @available(
        *,
        deprecated,
        message: "rewrite: .init(depth: $0.map { Cardinal(UInt(clamping: $0)) }, followSymlinks: $1, includeHidden: $2, onUndecodable: $3)"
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
            depth: maxDepth.map { Cardinal(UInt(clamping: $0)) },
            followSymlinks: followSymlinks,
            includeHidden: includeHidden,
            onUndecodable: onUndecodable
        )
    }
}
