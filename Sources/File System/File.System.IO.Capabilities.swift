#if IO
    public import Kernel
    public import Span
    #if os(Linux)
        public import Thread_Completion
    #endif

    extension File.System.IO {

        public struct Capabilities: Sendable {

            public let open:
                @Sendable (
                    borrowing File.Path,
                    POSIX.Kernel.File.Open.Mode
                ) async throws(File.System.IO.Error) -> POSIX.Kernel.Descriptor

            public let close: @Sendable (consuming POSIX.Kernel.Descriptor) async -> Void

            public let read:
                @Sendable (
                    borrowing POSIX.Kernel.Descriptor,
                    inout Span<Byte>.Output
                ) async throws(File.System.IO.Error) -> Int

            public let write:
                @Sendable (
                    borrowing POSIX.Kernel.Descriptor,
                    Span<Byte>
                ) async throws(File.System.IO.Error) -> Int

            public let stat:
                @Sendable (
                    borrowing File.Path
                ) async throws(File.System.IO.Error) -> POSIX.Kernel.File.Stats

            #if os(Linux)
                public let completion: POSIX.Kernel.Completion.Actor?
            #endif

            public init(
                open:
                    @Sendable @escaping (
                        borrowing File.Path,
                        POSIX.Kernel.File.Open.Mode
                    ) async throws(File.System.IO.Error) -> POSIX.Kernel.Descriptor,
                close: @Sendable @escaping (consuming POSIX.Kernel.Descriptor) async -> Void,
                read:
                    @Sendable @escaping (
                        borrowing POSIX.Kernel.Descriptor,
                        inout Span<Byte>.Output
                    ) async throws(File.System.IO.Error) -> Int,
                write:
                    @Sendable @escaping (
                        borrowing POSIX.Kernel.Descriptor,
                        Span<Byte>
                    ) async throws(File.System.IO.Error) -> Int,
                stat:
                    @Sendable @escaping (
                        borrowing File.Path
                    ) async throws(File.System.IO.Error) -> POSIX.Kernel.File.Stats
            ) {
                self.open = open
                self.close = close
                self.read = read
                self.write = write
                self.stat = stat
                #if os(Linux)
                    self.completion = nil
                #endif
            }

            #if os(Linux)
                public init(
                    open:
                        @Sendable @escaping (
                            borrowing File.Path,
                            POSIX.Kernel.File.Open.Mode
                        ) async throws(File.System.IO.Error) -> POSIX.Kernel.Descriptor,
                    close: @Sendable @escaping (consuming POSIX.Kernel.Descriptor) async -> Void,
                    read:
                        @Sendable @escaping (
                            borrowing POSIX.Kernel.Descriptor,
                            inout Span<Byte>.Output
                        ) async throws(File.System.IO.Error) -> Int,
                    write:
                        @Sendable @escaping (
                            borrowing POSIX.Kernel.Descriptor,
                            Span<Byte>
                        ) async throws(File.System.IO.Error) -> Int,
                    stat:
                        @Sendable @escaping (
                            borrowing File.Path
                        ) async throws(File.System.IO.Error) -> POSIX.Kernel.File.Stats,
                    completion: POSIX.Kernel.Completion.Actor
                ) {
                    self.open = open
                    self.close = close
                    self.read = read
                    self.write = write
                    self.stat = stat
                    self.completion = completion
                }
            #endif
        }
    }
#endif
