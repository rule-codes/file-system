#if IO
    #if os(Linux)
        import Thread
        import File_System
        import IO
        @_spi(Syscall) import Kernel
        import Kernel_File
        import Kernel_Completion
        import Linux_Kernel
        import Memory
        import Span
        import Kernel_Test_Support
        import Testing
        import Thread_Completion
        #if !DEBUG
            import Linux_Kernel_Memory_Standard
        #endif

        extension File.System.IO {
            @Suite(.serialized, .enabled(if: Kernel.IO.Uring.isSupported, "the kernel refuses io_uring"))
            struct Test {

                static let payload: [Byte] = (0..<1000).map { Byte(UInt8(truncatingIfNeeded: $0 &* 7 &+ 3)) }

                static func open(_ path: File.Path, truncate: Bool = true) throws -> Kernel.Descriptor {
                    try Kernel.File.Open.open(
                        path: path.view,
                        mode: .readWrite,
                        permissions: Kernel.File.Permissions(rawValue: 0o644),
                        options: truncate ? [.create, .truncate, .execClose] : [.execClose]
                    )
                }

                static func delete(_ path: File.Path) {
                    do throws(Kernel.File.Delete.Error) { try Kernel.File.Delete.delete(path.view) } catch {}
                }

                static func bytes(of lease: borrowing Kernel.Lease) -> [Byte] {
                    let span = lease.span
                    var bytes: [Byte] = []
                    for index in span.indices { bytes.append(span[index]) }
                    return bytes
                }

                #if !DEBUG
                    static func allocations(
                        reads rounds: Int,
                        io: IO<File.System.IO.Capabilities>,
                        path: File.Path
                    ) async throws -> Cardinal {
                        let fd = try File.System.IO.Test.open(path, truncate: false)
                        var lease = try await io.lease(minimum: 16)
                        var calls: Cardinal = .zero
                        for _ in 0..<rounds {
                            let before = Linux.Memory.Allocation.Count.capture()
                            let count = try await io.read(from: fd, into: &lease, offset: .init(0))
                            let after = Linux.Memory.Allocation.Count.capture()
                            precondition(count == Cardinal(UInt(File.System.IO.Test.payload.count)), "a read into the lease reads the whole file")
                            calls = calls.add.saturating(after.calls.subtract.saturating(before.calls))
                        }
                        lease.release()
                        await io.close(consume fd)
                        return calls
                    }
                #endif

                @Suite struct Integration {}

                @Suite(.serialized) struct Performance {}
            }
        }

        extension File.System.IO.Test.Integration {

            @Test(.timeLimit(.minutes(1)))
            func `a file read and written through leases equals one read and written through spans`() async throws {
                let executor = Thread.Executor()
                defer { executor.shutdown() }
                let completion = try Kernel.Completion.Actor()
                let io: IO<File.System.IO.Capabilities> = .completions(on: completion, blockingOn: executor)
                try await io.register(slots: 2, size: 4096)

                let spans = try File.Path(Kernel.Temporary.path(prefix: "fs-io-spans"))
                let leases = try File.Path(Kernel.Temporary.path(prefix: "fs-io-leases"))
                defer {
                    File.System.IO.Test.delete(spans)
                    File.System.IO.Test.delete(leases)
                }

                let first = try File.System.IO.Test.open(spans)
                let written = try await io.write(to: first, from: File.System.IO.Test.payload.span)
                #expect(Int(clamping: written) == File.System.IO.Test.payload.count)
                let buffer = UnsafeMutableBufferPointer<Byte>.allocate(capacity: File.System.IO.Test.payload.count)
                defer { unsafe buffer.deallocate() }
                var output = unsafe Span<Byte>.Output(buffer: buffer, initializedCount: 0)
                let spanReader = try File.System.IO.Test.open(spans, truncate: false)
                let read = try await io.read(from: spanReader, into: &output)
                let filled = unsafe output.finalize(for: buffer)
                let back = unsafe Array(buffer[0..<filled])
                await io.close(consume spanReader)
                await io.close(consume first)

                let second = try File.System.IO.Test.open(leases)
                var outgoing = try await io.lease(minimum: 4096)
                outgoing.fill { output in
                    for byte in File.System.IO.Test.payload { output.append(byte) }
                }
                let leaseWritten = try await io.write(to: second, from: outgoing)
                outgoing.release()
                await io.close(consume second)

                let reader = try File.System.IO.Test.open(leases, truncate: false)
                var incoming = try await io.lease(minimum: 4096)
                let leaseRead = try await io.read(from: reader, into: &incoming)
                await io.close(consume reader)

                #expect(leaseWritten == written)
                #expect(leaseRead == read)
                #expect(File.System.IO.Test.bytes(of: incoming) == back)
                #expect(back == File.System.IO.Test.payload)
                incoming.release()
            }

            @Test(.timeLimit(.minutes(1)))
            func `a lease moves nothing where the backend has none or the descriptor refuses it`() async throws {
                let executor = Thread.Executor()
                defer { executor.shutdown() }
                let io: IO<File.System.IO.Capabilities> = .completions(on: try Kernel.Completion.Actor(), blockingOn: executor)
                let blocking: IO<File.System.IO.Capabilities> = .blocking(on: executor)
                await #expect(throws: File.System.IO.Error.self) { _ = try await io.lease(minimum: 16) }
                try await io.register(slots: 1, size: 4096)
                var lease = try await io.lease(minimum: 4)
                lease.fill { output in output.append(Byte(bitPattern: 1)) }

                let writer = try await io.open("/dev/null", mode: .write)
                let reader = try await io.open("/dev/null", mode: .read)
                var errors: [File.System.IO.Error] = []
                do throws(File.System.IO.Error) { _ = try await blocking.read(from: reader, into: &lease) } catch { errors.append(error) }
                do throws(File.System.IO.Error) { _ = try await blocking.write(to: writer, from: lease) } catch { errors.append(error) }
                do throws(File.System.IO.Error) { _ = try await io.write(to: .invalid, from: lease) } catch { errors.append(error) }
                do throws(File.System.IO.Error) { _ = try await io.write(to: reader, from: lease) } catch { errors.append(error) }
                do throws(File.System.IO.Error) { _ = try await io.read(from: writer, into: &lease) } catch { errors.append(error) }
                #expect(errors == [.lease(.absent), .lease(.absent), .platform(.EBADF), .platform(.EBADF), .platform(.EBADF)])
                lease.release()
                await io.close(consume writer)
                await io.close(consume reader)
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
            extension File.System.IO.Test.Performance {

                @Test(.timeLimit(.minutes(1)))
                func `a read into a lease allocates nothing on a task that prefers the loop's executor`() async {
                    await #expect(processExitsWith: .success) {
                        let executor = Thread.Executor()
                        defer { executor.shutdown() }
                        let completion = try Kernel.Completion.Actor()
                        let io: IO<File.System.IO.Capabilities> = .completions(on: completion, blockingOn: executor)
                        try await io.register(slots: 1, size: 4096)

                        let path = try File.Path(Kernel.Temporary.path(prefix: "fs-io-lease-count"))
                        defer { File.System.IO.Test.delete(path) }
                        let writer = try File.System.IO.Test.open(path)
                        _ = try await io.write(to: writer, from: File.System.IO.Test.payload.span)
                        await io.close(consume writer)

                        let count = try await Task(executorPreference: completion.executor) {
                            _ = try await File.System.IO.Test.allocations(reads: 10, io: io, path: path)
                            return try await File.System.IO.Test.allocations(reads: 1_000, io: io, path: path)
                        }.value
                        #expect(count == 0)
                    }
                }
            }
        #endif
    #endif
#endif
