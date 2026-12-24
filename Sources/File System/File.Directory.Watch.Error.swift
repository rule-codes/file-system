#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux)

        public import Thread_Event
        internal import Kernel
        import Kernel_File
        public import Kernel_Event

        extension File.Directory.Watch {

            public enum Error: Swift.Error, Sendable, Equatable {

                case events(Kernel.Event.Failure)

                case open(File.Path, Kernel.File.Open.Error)

                case list(File.Path, File.Directory.Contents.Error)

                case limit(Int)

                case removed(File.Path)
            }
        }

    #endif
#endif
