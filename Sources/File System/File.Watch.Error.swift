#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux)

        public import Thread_Event
        public import Kernel
        import Kernel_File
        public import Kernel_Event

        extension File.Watch {

            public enum Error: Swift.Error, Sendable, Equatable {

                case events(Kernel.Event.Failure)

                case open(File.Path, Kernel.File.Open.Error)

                case stats(File.Path, Kernel.File.Stats.Error)

                case removed(File.Path)
            }
        }

    #endif
#endif
