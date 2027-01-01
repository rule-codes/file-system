#if (os(macOS) || os(Linux)) && !DEBUG
    #if os(Linux)
        import Benchmark
        import File_System
        import IO
        import Kernel
        import Kernel_Completion
        import Kernel_File
        import Testing
        import Thread
        import Thread_Completion

        extension Allocations {

            // CEILING: Two allocations for the whole counted call, the same for 1 read as for 1000: a read allocates nothing.
            @Test
            func `IO.read(from:into:offset:) reads into a lease without allocating per read`() async throws {
                let executor = Thread.Executor()
                defer { executor.shutdown() }
                let completion = try Kernel.Completion.Actor()
                let io: IO<File.System.IO.Capabilities> = .completions(on: completion, blockingOn: executor)
                try await io.register(slots: 1, size: 4096)

                let path: File.Path = "allocations-lease"
                try File(path).write.atomic(contentsOf: [Byte](repeating: Byte(bitPattern: 1), count: 1000))
                let fd = try Kernel.File.Open.open(
                    path: path.view,
                    mode: .readWrite,
                    permissions: Kernel.File.Permissions(rawValue: 0o644),
                    options: [.execClose]
                )
                var lease = try await io.lease(minimum: 16)
                Self.record(
                    "IO.read(from: borrowing Kernel.Descriptor, into: inout Kernel.Lease, offset: Kernel.File.Offset?)",
                    expected: 2
                ) {
                    do {
                        try await withTaskExecutorPreference(completion.executor) {
                            for _ in 0..<1_000 {
                                Benchmark.consume(try await io.read(from: fd, into: &lease, offset: .init(0)))
                            }
                        }
                    } catch {
                        Issue.record("the counted call threw")
                    }
                }
                lease.release()
                await io.close(consume fd)
            }
        }
    #endif
#endif
