#if IO
    #if !os(Windows)

        public import Thread_Completion
        import Kernel
        import Kernel_Completion

        extension Kernel.Completion.Failure {

            @usableFromInline
            var fileSystemError: File.System.IO.Error {
                switch self {
                case .cancelled:
                    return .cancelled

                case .shutdown:
                    return .shutdown

                case .invalidDescriptor:
                    return .platform(.EBADF)

                case .tooManyOpen:
                    return .platform(.EMFILE)

                case .platform(let code):
                    return .platform(code)

                case .kernel:
                    return .platform(.EIO)
                }
            }
        }

    #endif
#endif
