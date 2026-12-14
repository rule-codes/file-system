#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

        public import Thread_Event
        internal import Kernel

        extension File.Directory.Watch {

            public enum Error: Swift.Error, Sendable, Equatable {

                case events(POSIX.Kernel.Event.Failure)

                case open(File.Path, POSIX.Kernel.File.Open.Error)

                case list(File.Path, File.Directory.Contents.Error)

                case limit(Int)

                case removed(File.Path)
            }
        }

    #endif
#endif
