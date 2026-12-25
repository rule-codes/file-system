#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        #if !os(Windows)
            public import Thread_Event
            public import Kernel_Event
        #endif
        public import Kernel
        import Kernel_File

        extension File.Directory.Watch {

            public enum Error: Swift.Error, Sendable, Hashable {

                #if !os(Windows)
                    case events(Kernel.Event.Failure)
                #endif

                case open(File.Path, Kernel.File.Open.Error)

                case list(File.Path, File.Directory.Contents.Error)

                case limit(Int)

                case removed(File.Path)
            }
        }

    #endif
#endif
