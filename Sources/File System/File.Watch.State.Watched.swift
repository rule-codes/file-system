#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        import Kernel

        extension File.Watch.State {
            internal struct Watched {
                let subscription: File.Watch.Subscription
                let node: Node
            }
        }

    #endif
#endif
