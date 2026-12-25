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

    #elseif os(Windows)

        import Microsoft_Windows_32_Kernel_Directory
        import Microsoft_Windows_32_Kernel_IO

        extension File.Watch.Instance {

            internal enum Failure: Swift.Error {
                case port(Microsoft.Windows32.Kernel.IO.Completion.Port.Error)
                case changes(Microsoft.Windows32.Kernel.Directory.Changes.Error)
            }
        }

    #endif
#endif
