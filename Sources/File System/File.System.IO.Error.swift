#if IO
    public import Kernel
    #if os(Linux)
        public import Thread_Completion
    #endif

    extension File.System.IO {

        public enum Error: Swift.Error, Sendable {

            case open(POSIX.Kernel.File.Open.Error)

            case stat(POSIX.Kernel.File.Stats.Error)

            case read(POSIX.Kernel.IO.Read.Error)

            case write(POSIX.Kernel.IO.Write.Error)

            case cancelled

            case shutdown

            case platform(Error::Error.Code)

            #if os(Linux)
                case lease(POSIX.Kernel.Lease.Error)
            #endif
        }
    }
#endif
