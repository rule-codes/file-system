#if IO
    #if os(Linux)

        import Kernel
        import Kernel_Completion
        import Thread_Completion

        extension Kernel.Completion.Event.Result {

            internal func transferred() throws(Kernel.Completion.Failure) -> Cardinal {
                if let failure { throw Kernel.Completion.Failure(failure) }
                return Cardinal(UInt(clamping: rawValue))
            }
        }

    #endif
#endif
