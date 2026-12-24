#if Watch
    #if os(Linux)

        @_spi(Syscall) internal import Kernel
        internal import Kernel_File

        extension Kernel.File.Open.Error {

            internal init(_ error: Kernel.File.Inotify.Error) {
                switch error {
                case .limit:
                    self = .handle(.limit(.system))

                case .create(let code), .add(let code), .remove(let code), .read(let code):
                    self.init(code: code)

                case .truncated, .wouldBlock:
                    self = .handle(.invalid)
                }
            }
        }

    #endif
#endif
