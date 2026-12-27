#if Watch && os(Linux)
    @_spi(Syscall) import Kernel
    import Kernel_File
    import Testing

    @testable import File_System

    @Suite struct `Kernel.File.Open.Error Tests` {
        @Test func `each way a watch fails has its own open error`() {
            for error in [.create(.ENOENT), .add(.ENOENT), .remove(.ENOENT), .read(.ENOENT)] as [Kernel.File.Inotify.Error] {
                #expect(Kernel.File.Open.Error(error) == .path(.notFound))
            }
            #expect(Kernel.File.Open.Error(.limit) == .handle(.limit(.system)))
            #expect(Kernel.File.Open.Error(.truncated) == .handle(.invalid))
            #expect(Kernel.File.Open.Error(.wouldBlock) == .handle(.invalid))
        }
    }
#endif
