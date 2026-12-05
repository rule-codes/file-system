#if IO
    import Thread_Executor
    import File_System
    import File_System_Test_Support
    import IO_Kernel
    @_spi(Syscall) import Kernel
    import Kernel_Test_Support
    import Memory
    import Span
    import Testing

    enum `File.System.IO Tests` {}

    extension `File.System.IO Tests` {
        @Suite
        struct `File.System.IO — smoke tests` {

            @Test
            func `open → stat → close via blocking strategy`() async throws {
                let executor = Kernel.Thread.Executor()
                defer { executor.shutdown() }

                let io: IO<File.System.IO.Capabilities> = .blocking(on: executor)

                let pathString = Kernel.Temporary.filePath(prefix: "fs-io-test")
                let path = try File.Path(pathString)

                var fd: Kernel.Descriptor = .invalid
                fd = try Kernel.File.Open.open(
                    path: path.view,
                    mode: .readWrite,
                    options: [.create, .execClose],
                    permissions: Kernel.File.Permissions(rawValue: 0o644)
                )
                defer {
                    do throws(Kernel.File.Delete.Error) { try Kernel.File.Delete.delete(path.view) } catch {}
                }

                let stats = try await io.stat(path)
                #expect(stats.size.underlying == 0)

                await io.close(consume fd)
            }

            @Test
            func `default() chain returns a working IO on the host`() async throws {
                let executor = Kernel.Thread.Executor()
                defer { executor.shutdown() }
                let io: IO<File.System.IO.Capabilities> = .default(on: executor)

                let pathString = Kernel.Temporary.filePath(prefix: "fs-io-default")
                let path = try File.Path(pathString)
                defer {
                    do throws(Kernel.File.Delete.Error) { try Kernel.File.Delete.delete(path.view) } catch {}
                }
                var fd: Kernel.Descriptor = .invalid
                fd = try Kernel.File.Open.open(
                    path: path.view,
                    mode: .readWrite,
                    options: [.create, .execClose],
                    permissions: Kernel.File.Permissions(rawValue: 0o644)
                )

                let stats = try await io.stat(path)
                #expect(stats.size.underlying == 0)

                await io.close(consume fd)
            }

            @Test
            func `write → stat via blocking strategy`() async throws {
                let executor = Kernel.Thread.Executor()
                defer { executor.shutdown() }

                let io: IO<File.System.IO.Capabilities> = .blocking(on: executor)

                let pathString = Kernel.Temporary.filePath(prefix: "fs-io-rw")
                let path = try File.Path(pathString)
                defer {
                    do throws(Kernel.File.Delete.Error) { try Kernel.File.Delete.delete(path.view) } catch {}
                }

                var fd: Kernel.Descriptor = .invalid
                fd = try Kernel.File.Open.open(
                    path: path.view,
                    mode: .readWrite,
                    options: [.create, .truncate, .execClose],
                    permissions: Kernel.File.Permissions(rawValue: 0o644)
                )

                let payload: [Byte] = ([0xDE, 0xAD, 0xBE, 0xEF] as [UInt8]).map(Byte.init(bitPattern:))
                let written = try await io.write(to: fd, from: payload.span)
                #expect(Int(clamping: written) == payload.count)

                let stats = try await io.stat(path)
                #expect(stats.size.underlying == UInt64(payload.count))

                await io.close(consume fd)
            }
        }
    }
#endif
