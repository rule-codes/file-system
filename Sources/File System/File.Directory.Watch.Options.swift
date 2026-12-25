#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        public import Kernel

        extension File.Directory.Watch {

            public struct Options: Sendable {

                public var includeHidden: Bool

                public var limit: Cardinal

                public var latency: Swift.Duration

                public var descend: @Sendable (File.Directory.Entry) -> Bool

                internal let pause: @Sendable (Swift.Duration) async -> Void

                public init(
                    includeHidden: Bool = false,
                    limit: Cardinal = 1024,
                    latency: Swift.Duration = .zero,
                    clock: some _Concurrency.Clock<Swift.Duration> = ContinuousClock(),
                    descend: @escaping @Sendable (File.Directory.Entry) -> Bool = { _ in true }
                ) {
                    self.includeHidden = includeHidden
                    self.limit = limit
                    self.latency = latency
                    self.descend = descend
                    self.pause = File.Watch.pause(on: clock)
                }
            }
        }

    #endif
#endif
