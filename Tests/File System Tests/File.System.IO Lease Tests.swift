#if IO
    #if os(Linux)
        import Thread
        import File_System
        import IO
        @_spi(Syscall) import Kernel
        import Linux_Kernel
        import Memory
        import Span
        import Kernel_Test_Support
        import Testing
        import Thread_Completion

        @Suite(.serialized, .enabled(if: Linux.Kernel.IO.Uring.isSupported, "the kernel refuses io_uring"))
        struct `File.System.IO Lease Tests` {

            static let payload: [Byte] = (0..<1000).map { Byte(UInt8(truncatingIfNeeded: $0 &* 7 &+ 3)) }

            static func open(_ path: File.Path, truncate: Bool = true) throws -> POSIX.Kernel.Descriptor {
                try POSIX.Kernel.File.Open.open(
                    path: path.view,
                    mode: .readWrite,
                    permissions: POSIX.Kernel.File.Permissions(rawValue: 0o644),
                    options: truncate ? [.create, .truncate, .execClose] : [.execClose]
                )
            }

            static func delete(_ path: File.Path) {
                do throws(POSIX.Kernel.File.Delete.Error) { try POSIX.Kernel.File.Delete.delete(path.view) } catch {}
            }

            static func bytes(of lease: borrowing POSIX.Kernel.Lease) -> [Byte] {
                let span = lease.span
                var bytes: [Byte] = []
                for index in span.indices { bytes.append(span[index]) }
                return bytes
            }

            @Test(.timeLimit(.minutes(1)))
            func `a file read and written through leases equals one read and written through spans`() async throws {
                let executor = Thread.Executor()
                defer { executor.shutdown() }
                let completion = try POSIX.Kernel.Completion.Actor()
                let io: IO<File.System.IO.Capabilities> = .completions(on: completion, blockingOn: executor)
                try await io.register(slots: 2, size: 4096)

                let spans = try File.Path(POSIX.Kernel.Temporary.path(prefix: "fs-io-spans"))
                let leases = try File.Path(POSIX.Kernel.Temporary.path(prefix: "fs-io-leases"))
                defer {
                    Self.delete(spans)
                    Self.delete(leases)
                }

                let first = try Self.open(spans)
                let written = try await io.write(to: first, from: Self.payload.span)
                #expect(Int(clamping: written) == Self.payload.count)
                let buffer = UnsafeMutableBufferPointer<Byte>.allocate(capacity: Self.payload.count)
                defer { unsafe buffer.deallocate() }
                var output = unsafe Span<Byte>.Output(buffer: buffer, initializedCount: 0)
                let spanReader = try Self.open(spans, truncate: false)
                let read = try await io.read(from: spanReader, into: &output)
                let filled = unsafe output.finalize(for: buffer)
                let back = unsafe Array(buffer[0..<filled])
                await io.close(consume spanReader)
                await io.close(consume first)

                let second = try Self.open(leases)
                var outgoing = try await io.lease(minimum: 4096)
                outgoing.fill { output in
                    for byte in Self.payload { output.append(byte) }
                }
                let leaseWritten = try await io.write(to: second, from: outgoing)
                outgoing.release()
                await io.close(consume second)

                let reader = try Self.open(leases, truncate: false)
                var incoming = try await io.lease(minimum: 4096)
                let leaseRead = try await io.read(from: reader, into: &incoming)
                await io.close(consume reader)

                #expect(leaseWritten == written)
                #expect(leaseRead == read)
                #expect(Self.bytes(of: incoming) == back)
                #expect(back == Self.payload)
                incoming.release()
            }

            @Test(.timeLimit(.minutes(1)))
            func `the blocking backend has no lease`() async throws {
                let executor = Thread.Executor()
                defer { executor.shutdown() }
                let io: IO<File.System.IO.Capabilities> = .blocking(on: executor)
                await #expect {
                    _ = try await io.lease(minimum: 16)
                } throws: { error in
                    guard case .lease(.absent) = error as? File.System.IO.Error else { return false }
                    return true
                }
            }
        }

        #if !DEBUG
            import Linux_Kernel_Memory_Standard

            extension `File.System.IO Lease Tests` {

                static func allocations(
                    reads rounds: Int,
                    io: IO<File.System.IO.Capabilities>,
                    path: File.Path
                ) async throws -> Cardinal {
                    let fd = try Self.open(path, truncate: false)
                    var lease = try await io.lease(minimum: 16)
                    var calls: Cardinal = .zero
                    for _ in 0..<rounds {
                        let before = Linux.Memory.Allocation.Count.capture()
                        let count = try await io.read(from: fd, into: &lease, offset: .init(0))
                        let after = Linux.Memory.Allocation.Count.capture()
                        precondition(count == Cardinal(UInt(Self.payload.count)), "a read into the lease reads the whole file")
                        calls += after.calls.subtract.saturating(before.calls)
                    }
                    lease.release()
                    await io.close(consume fd)
                    return calls
                }

                @Test(.timeLimit(.minutes(1)))
                func `a read into a lease allocates nothing on a task that prefers the loop's executor`() async throws {
                    let executor = Thread.Executor()
                    defer { executor.shutdown() }
                    let completion = try POSIX.Kernel.Completion.Actor()
                    let io: IO<File.System.IO.Capabilities> = .completions(on: completion, blockingOn: executor)
                    try await io.register(slots: 1, size: 4096)

                    let path = try File.Path(POSIX.Kernel.Temporary.path(prefix: "fs-io-lease-count"))
                    defer { Self.delete(path) }
                    let writer = try Self.open(path)
                    _ = try await io.write(to: writer, from: Self.payload.span)
                    await io.close(consume writer)

                    let count = try await Task(executorPreference: completion.executor) {
                        _ = try await Self.allocations(reads: 10, io: io, path: path)
                        return try await Self.allocations(reads: 1_000, io: io, path: path)
                    }.value
                    #expect(count == 0)
                }
            }
        #endif
    #endif
#endif
