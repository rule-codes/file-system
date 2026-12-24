#if Watch
    #if os(Linux)

        import Kernel
        import Kernel_File

        extension File.Watch {

            internal struct Subscription: Sendable {
                internal let watch: Kernel.File.Inotify.Watch
            }
        }

    #endif
#endif
