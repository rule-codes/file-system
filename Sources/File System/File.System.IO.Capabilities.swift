#if IO
    public import Kernel
    import Kernel_File
    import Kernel_Completion
    public import Span
    #if os(Linux)
        public import Thread_Completion
    #endif

    extension File.System.IO {

        public struct Capabilities: Sendable {

            public let open:
                @Sendable (
                    borrowing File.Path,
                    Kernel.File.Open.Mode,
                    Kernel.File.Permissions,
                    Kernel.File.Open.Options
                ) async throws(File.System.IO.Error) -> Kernel.Descriptor

            public let close: @Sendable (consuming Kernel.Descriptor) async -> Void

            public let read:
                @Sendable (
                    borrowing Kernel.Descriptor,
                    inout Span<Byte>.Output
                ) async throws(File.System.IO.Error) -> Cardinal

            public let write:
                @Sendable (
                    borrowing Kernel.Descriptor,
                    Span<Byte>
                ) async throws(File.System.IO.Error) -> Cardinal

            public let stat:
                @Sendable (
                    borrowing File.Path
                ) async throws(File.System.IO.Error) -> Kernel.File.Stats

            #if os(Linux)
                public let completion: Kernel.Completion.Actor?
            #endif

            public init(
                open:
                    @Sendable @escaping (
                        borrowing File.Path,
                        Kernel.File.Open.Mode,
                        Kernel.File.Permissions,
                        Kernel.File.Open.Options
                    ) async throws(File.System.IO.Error) -> Kernel.Descriptor,
                close: @Sendable @escaping (consuming Kernel.Descriptor) async -> Void,
                read:
                    @Sendable @escaping (
                        borrowing Kernel.Descriptor,
                        inout Span<Byte>.Output
                    ) async throws(File.System.IO.Error) -> Cardinal,
                write:
                    @Sendable @escaping (
                        borrowing Kernel.Descriptor,
                        Span<Byte>
                    ) async throws(File.System.IO.Error) -> Cardinal,
                stat:
                    @Sendable @escaping (
                        borrowing File.Path
                    ) async throws(File.System.IO.Error) -> Kernel.File.Stats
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
                            Kernel.File.Open.Mode,
                            Kernel.File.Permissions,
                            Kernel.File.Open.Options
                        ) async throws(File.System.IO.Error) -> Kernel.Descriptor,
                    close: @Sendable @escaping (consuming Kernel.Descriptor) async -> Void,
                    read:
                        @Sendable @escaping (
                            borrowing Kernel.Descriptor,
                            inout Span<Byte>.Output
                        ) async throws(File.System.IO.Error) -> Cardinal,
                    write:
                        @Sendable @escaping (
                            borrowing Kernel.Descriptor,
                            Span<Byte>
                        ) async throws(File.System.IO.Error) -> Cardinal,
                    stat:
                        @Sendable @escaping (
                            borrowing File.Path
                        ) async throws(File.System.IO.Error) -> Kernel.File.Stats,
                    completion: Kernel.Completion.Actor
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
