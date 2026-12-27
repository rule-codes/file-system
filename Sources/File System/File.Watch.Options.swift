#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        extension File.Watch {

            public struct Options: Sendable {

                public var latency: Swift.Duration

                internal let pause: @Sendable (Swift.Duration) async -> Void

                public init(
                    latency: Swift.Duration = .zero,
                    clock: some _Concurrency.Clock<Swift.Duration> = ContinuousClock()
                ) {
                    self.latency = latency
                    self.pause = File.Watch.pause(on: clock)
                }
            }
        }

        extension File.Watch {

            internal static func pause(
                on clock: some _Concurrency.Clock<Swift.Duration>
            ) -> @Sendable (Swift.Duration) async -> Void {
                { duration in
                    // swift-linter:disable:next do throws for typed catch
                    // REASON: Clock.sleep throws untyped CancellationError, its only failure; a cancelled pause ends early and the watch then sees the cancellation.
                    do {
                        try await clock.sleep(for: Swift.min(duration, .seconds(3_155_760_000)))
                    } catch {
                        return
                    }
                }
            }
        }

    #endif
#endif
