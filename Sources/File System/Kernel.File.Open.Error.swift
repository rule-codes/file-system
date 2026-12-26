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

    #elseif os(Windows)

        import Error
        import Kernel
        import Microsoft_Windows_32_Kernel_Directory
        import Microsoft_Windows_32_Kernel_IO

        extension Kernel.File.Open.Error {

            internal init(_ failure: File.Watch.Instance.Failure) {
                switch failure {
                case .port(let error):
                    switch error {
                    case .create(let code), .associate(let code), .dequeue(let code), .post(let code),
                        .read(let code), .write(let code), .result(let code), .notification(let code):
                        self = .platform(.init(code: code))

                    case .timeout:
                        self = .handle(.invalid)
                    }

                case .changes(let error):
                    switch error {
                    case .open(let code), .request(let code):
                        self = .platform(.init(code: .win32(code)))

                    case .malformed:
                        self = .handle(.invalid)
                    }
                }
            }
        }

    #endif
#endif
