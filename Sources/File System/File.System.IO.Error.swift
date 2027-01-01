#if IO
    public import Kernel
    import Kernel_File
    #if os(Linux)
        public import Thread_Completion
    #endif

    extension File.System.IO {

        public enum Error: Swift.Error {

            case open(Kernel.File.Open.Error)

            case stat(Kernel.File.Stats.Error)

            case read(Kernel.IO.Read.Error)

            case write(Kernel.IO.Write.Error)

            case cancelled

            case shutdown

            case platform(Error::Error.Code)

            #if os(Linux)
                case lease(Kernel.Lease.Error)
            #endif
        }
    }

    extension File.System.IO.Error: Swift.Hashable {}
#endif

#if IO
    extension File.System.IO.Error: Swift.Equatable {}
#endif
