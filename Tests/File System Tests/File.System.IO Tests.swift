#if IO
    import Thread
    import File_System
    import File_System_Test_Support
    import IO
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
                let executor = Thread.Executor()
                defer { executor.shutdown() }

                let io: IO<File.System.IO.Capabilities> = .blocking(on: executor)

                let pathString = POSIX.Kernel.Temporary.path(prefix: "fs-io-test")
                let path = try File.Path(pathString)

                var fd: POSIX.Kernel.Descriptor = .invalid
                fd = try POSIX.Kernel.File.Open.open(path: path.view, mode: .readWrite, permissions: POSIX.Kernel.File.Permissions(rawValue: 0o644), options: [.create, .execClose])
                defer {
                    do throws(POSIX.Kernel.File.Delete.Error) { try POSIX.Kernel.File.Delete.delete(path.view) } catch {}
                }

                let stats = try await io.stat(path)
                #expect(stats.size.underlying == 0)

                await io.close(consume fd)
            }

            @Test
            func `default() chain returns a working IO on the host`() async throws {
                let executor = Thread.Executor()
                defer { executor.shutdown() }
                let io: IO<File.System.IO.Capabilities> = .default(on: executor)

                let pathString = POSIX.Kernel.Temporary.path(prefix: "fs-io-default")
                let path = try File.Path(pathString)
                defer {
                    do throws(POSIX.Kernel.File.Delete.Error) { try POSIX.Kernel.File.Delete.delete(path.view) } catch {}
                }
                var fd: POSIX.Kernel.Descriptor = .invalid
                fd = try POSIX.Kernel.File.Open.open(path: path.view, mode: .readWrite, permissions: POSIX.Kernel.File.Permissions(rawValue: 0o644), options: [.create, .execClose])

                let stats = try await io.stat(path)
                #expect(stats.size.underlying == 0)

                await io.close(consume fd)
            }

            @Test
            func `write → stat via blocking strategy`() async throws {
                let executor = Thread.Executor()
                defer { executor.shutdown() }

                let io: IO<File.System.IO.Capabilities> = .blocking(on: executor)

                let pathString = POSIX.Kernel.Temporary.path(prefix: "fs-io-rw")
                let path = try File.Path(pathString)
                defer {
                    do throws(POSIX.Kernel.File.Delete.Error) { try POSIX.Kernel.File.Delete.delete(path.view) } catch {}
                }

                var fd: POSIX.Kernel.Descriptor = .invalid
                fd = try POSIX.Kernel.File.Open.open(path: path.view, mode: .readWrite, permissions: POSIX.Kernel.File.Permissions(rawValue: 0o644), options: [.create, .truncate, .execClose])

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
