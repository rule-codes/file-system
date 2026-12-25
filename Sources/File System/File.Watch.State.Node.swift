#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        import Kernel

        extension File.Watch.State {
            internal struct Node: Equatable {
                let inode: Kernel.Inode
                let device: Kernel.Device
            }
        }

    #endif
#endif
