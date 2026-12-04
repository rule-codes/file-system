#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

        public import Kernel

        extension File.Directory.Watch {

            public struct Options: Sendable {

                /// Whether directories whose names start with a dot are watched.
                public var includeHidden: Bool

                /// The most directories watched at once, each holding one descriptor.
                public var limit: Cardinal

                /// How long to keep gathering changes after the first one before yielding, so a burst
                /// such as a copy of many files reports each directory once. Zero yields at once.
                public var latency: Swift.Duration

                /// Whether a subdirectory is watched, and its subtree with it.
                public var descend: @Sendable (File.Directory.Entry) -> Bool

                public init(
                    includeHidden: Bool = false,
                    limit: Cardinal = 1024,
                    latency: Swift.Duration = .zero,
                    descend: @escaping @Sendable (File.Directory.Entry) -> Bool = { _ in true }
                ) {
                    self.includeHidden = includeHidden
                    self.limit = limit
                    self.latency = latency
                    self.descend = descend
                }
            }
        }

        extension File.Directory.Watch.Options {

            @available(
                *,
                deprecated,
                message: "rewrite: .init(includeHidden: $0, limit: Cardinal(UInt(clamping: $1)), latency: $2, descend: $3)"
            )
            @_disfavoredOverload
            public init(
                includeHidden: Bool,
                limit: Int,
                latency: Swift.Duration,
                descend: @escaping @Sendable (File.Directory.Entry) -> Bool
            ) {
                self.init(
                    includeHidden: includeHidden,
                    limit: Cardinal(UInt(clamping: limit)),
                    latency: latency,
                    descend: descend
                )
            }
        }

    #endif
#endif
