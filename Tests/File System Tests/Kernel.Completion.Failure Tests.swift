#if IO && !os(Windows)
    import Kernel
    import Testing
    import Thread_Completion

    @testable import File_System

    @Suite struct `Kernel.Completion.Failure Tests` {
        @Test func `each way a completion fails has its own file system error`() {
            let expected: [(Kernel.Completion.Failure, File.System.IO.Error)] = [
                (.cancelled, .cancelled), (.shutdown, .shutdown), (.invalidDescriptor, .platform(.EBADF)), (.tooManyOpen, .platform(.EMFILE)),
                (.platform(.ENOSPC), .platform(.ENOSPC)), (.kernel(.platform(.ENOSYS)), .platform(.EIO)),
            ]
            for (failure, error) in expected { #expect(failure.fileSystemError == error) }
        }
    }
#endif
