#if IO
    #if os(Linux)
        @testable import File_System_Test_Support
        import IO
        @_spi(Syscall) import Kernel
        import Kernel_Completion
        import Kernel_File
        import Linux_Kernel
        import Span
        import Standard_Library_Extensions_Test_Support
        import Testing
        import Thread
        import Thread_Completion

        @testable import File_System

        enum `File.System.IO Usage Tests` {}

        extension `File.System.IO Usage Tests` {
            @Suite
            struct Test {

                static let payload: [Byte] = [1, 2, 3, 4].map(Byte.init(bitPattern:))

                static func roundTrip(_ io: IO<File.System.IO.Capabilities>, at path: File.Path) async throws -> [Byte] {
                    let writer = try Kernel.File.Open.open(
                        path: path.view,
                        mode: .write,
                        permissions: Kernel.File.Permissions(rawValue: 0o644),
                        options: [.create, .execClose]
                    )
                    let written: Cardinal = try await io.write(to: writer, from: payload.span)
                    #expect(Int(clamping: written) == payload.count)
                    await io.close(consume writer)

                    let reader = try await io.open(path, mode: .read)
                    let buffer = UnsafeMutableBufferPointer<Byte>.allocate(capacity: 16)
                    defer { unsafe buffer.deallocate() }
                    var output = unsafe Span<Byte>.Output(buffer: buffer, initializedCount: 0)
                    let _: Cardinal = try await io.read(from: reader, into: &output)
                    let filled = unsafe output.finalize(for: buffer)
                    let back = unsafe Array(buffer[0..<filled])
                    await io.close(consume reader)
                    return back
                }

                @Test(.hang)
                func `the blocking strategy reads back what it wrote`() async throws {
                    let executor = Thread.Executor()
                    defer { executor.shutdown() }
                    let directory = try File.Directory.Temporary.create(prefix: "fs-io-blocking")
                    defer { File.Directory.Temporary.remove(directory) }
                    let io: IO<File.System.IO.Capabilities> = .blocking(on: executor)
                    let back = try await Self.roundTrip(io, at: directory / "file")
                    #expect(back == Self.payload)
                    await io.runner.shutdown()
                }

                @Test(.hang, .enabled(if: Kernel.IO.Uring.isSupported, "the kernel refuses io_uring"))
                func `the completion strategy opens and reads back what it wrote`() async throws {
                    let executor = Thread.Executor()
                    defer { executor.shutdown() }
                    let completion = try Kernel.Completion.Actor()
                    let directory = try File.Directory.Temporary.create(prefix: "fs-io-completions")
                    defer { File.Directory.Temporary.remove(directory) }
                    let io: IO<File.System.IO.Capabilities> = .completions(on: completion, blockingOn: executor)
                    let back = try await Self.roundTrip(io, at: directory / "file")
                    #expect(back == Self.payload)
                    await io.runner.shutdown()
                }

                @Test
                func `a completion failure is the file system failure of the same cause`() {
                    #expect("\(Kernel.Completion.Failure.cancelled.fileSystemError)" == "\(File.System.IO.Error.cancelled)")
                    #expect("\(Kernel.Completion.Failure.shutdown.fileSystemError)" == "\(File.System.IO.Error.shutdown)")
                    #expect("\(Kernel.Completion.Failure.invalidDescriptor.fileSystemError)" == "\(File.System.IO.Error.platform(.EBADF))")
                    #expect("\(Kernel.Completion.Failure.tooManyOpen.fileSystemError)" == "\(File.System.IO.Error.platform(.EMFILE))")
                    #expect("\(Kernel.Completion.Failure.platform(.EACCES).fileSystemError)" == "\(File.System.IO.Error.platform(.EACCES))")
                }
            }
        }
    #endif
#endif
