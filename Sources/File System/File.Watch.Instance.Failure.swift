#if Watch
    #if os(Linux)

        import Thread_Event
        import Kernel
        import Kernel_File
        import Kernel_Event

        extension File.Watch.Instance {

            internal enum Failure: Swift.Error {
                case inotify(Kernel.File.Inotify.Error)
                case events(Kernel.Event.Failure)
            }
        }

    #endif
#endif
