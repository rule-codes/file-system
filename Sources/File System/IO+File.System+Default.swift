#if IO
    public import Thread_Executor
    public import IO_Kernel
    public import Kernel

    #if os(Linux)
        import Linux_Kernel_IO_Uring
    #endif

    extension IO where Capabilities == File.System.IO.Capabilities {

        public static func `default`(
            on executor: Kernel::Kernel.Thread.Executor
        ) -> IO<File.System.IO.Capabilities> {
            #if os(Linux)
                if Linux.Kernel.IO.Uring.isSupported {
                    let proactor: Kernel::Kernel.Completion.Actor?
                    do throws(Kernel::Kernel.Completion.Error) {
                        proactor = try Kernel::Kernel.Completion.Actor.shared()
                    } catch {
                        proactor = nil
                    }
                    if let proactor {
                        return .completions(on: proactor, blockingOn: executor)
                    }
                }
            #endif
            return .blocking(on: executor)
        }
    }
#endif
