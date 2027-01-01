#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        #if !os(Windows)
            public import Thread_Event
            public import Kernel_Event
        #endif
        public import Kernel
        import Kernel_File

        extension File.Watch {

            public enum Error: Swift.Error, Equatable {

                #if !os(Windows)
                    case events(Kernel.Event.Failure)
                #endif

                case open(File.Path, Kernel.File.Open.Error)

                case stats(File.Path, Kernel.File.Stats.Error)

                case removed(File.Path)
            }
        }

        extension File.Watch.Error: Swift.Hashable {}
    #endif
#endif
