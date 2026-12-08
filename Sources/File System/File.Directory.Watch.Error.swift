#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

        public import IO_Kernel
        public import Kernel

        extension File.Directory.Watch {

            public enum Error: Swift.Error, Sendable, Equatable {

                /// The event actor could not be reached, or refused to watch a directory.
                case events(Kernel.Event.Failure)

                /// A directory could not be opened for watching.
                case open(File.Path, Kernel.File.Open.Error)

                /// The watched directory could not be listed.
                case list(File.Path, File.Directory.Contents.Error)

                /// Watching another directory would pass `Options.limit`.
                case limit(Int)

                /// The watched directory itself was deleted, renamed or revoked.
                case removed(File.Path)
            }
        }

    #endif
#endif
