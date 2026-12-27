#if IO && !os(Windows)
    import Thread
    import File_System
    import File_System_Test_Support
    import IO
    import Kernel
    import Kernel_File
    import Kernel_Completion
    #if os(Linux)
        import Thread_Completion
    #endif
    import Testing

    @Suite
    struct `IO where Capabilities is File.System.IO.Capabilities Tests` {
        enum Backend: CaseIterable, Sendable {
            case blocking
            case completions

            static var available: [Self] {
                #if os(Linux)
                    Kernel.IO.Uring.isSupported ? allCases : [.blocking]
                #else
                    [.blocking]
                #endif
            }
        }

        private static func withIO(
            _ backend: Backend,
            _ body: (IO<File.System.IO.Capabilities>, File.Path) async throws -> Void
        ) async throws {
            let executor = Thread.Executor()
            defer { executor.shutdown() }
            let io: IO<File.System.IO.Capabilities>
            switch backend {
            case .blocking:
                io = .blocking(on: executor)

            case .completions:
                #if os(Linux)
                    io = .completions(on: try Kernel.Completion.Actor(), blockingOn: executor)
                #else
                    io = .blocking(on: executor)
                #endif
            }
            try await File.Directory.temporary { directory in
                try await body(io, directory.path)
            }
            await io.runner.shutdown()
        }

        private static func permissions(of path: File.Path) throws -> UInt16 {
            try Kernel.File.Stats.get(path: path.view).permissions.rawValue & 0o777
        }

        private static func create(
            _ path: File.Path,
            _ permissions: UInt16,
            on io: IO<File.System.IO.Capabilities>
        ) async throws {
            let descriptor = try await io.open(
                path,
                mode: .write,
                permissions: Kernel.File.Permissions(rawValue: permissions),
                options: [.create, .exclusive, .execClose]
            )
            await io.close(consume descriptor)
        }

        @Test(arguments: Backend.available)
        func `a created file has the permissions asked, less the mask`(backend: Backend) async throws {
            try await Self.withIO(backend) { io, directory in
                try await Self.create(directory / "all", 0o777, on: io)
                let allowed = try Self.permissions(of: directory / "all")
                for asked: UInt16 in [0o600, 0o400, 0o666] {
                    let path = directory / (try File.Path.Component("file-\(asked)"))
                    try await Self.create(path, asked, on: io)
                    #expect(try Self.permissions(of: path) == asked & allowed)
                }
            }
        }

        @Test(arguments: Backend.available)
        func `creating without stated permissions gives 0644 less the mask`(backend: Backend) async throws {
            try await Self.withIO(backend) { io, directory in
                try await Self.create(directory / "all", 0o777, on: io)
                let allowed = try Self.permissions(of: directory / "all")
                let descriptor = try await io.open(directory / "file", mode: .write, options: [.create, .execClose])
                await io.close(consume descriptor)
                #expect(try Self.permissions(of: directory / "file") == 0o644 & allowed)
            }
        }

        @Test(arguments: Backend.available)
        func `exclusive creation of an existing file fails`(backend: Backend) async throws {
            try await Self.withIO(backend) { io, directory in
                try await Self.create(directory / "file", 0o600, on: io)
                await #expect(throws: File.System.IO.Error.open(.path(.exists))) {
                    try await Self.create(directory / "file", 0o600, on: io)
                }
            }
        }

        @Test(arguments: Backend.available)
        func `no-follow refuses a link and opens a plain file`(backend: Backend) async throws {
            try await Self.withIO(backend) { io, directory in
                try await Self.create(directory / "plain", 0o600, on: io)
                try File.System.Link.Symbolic.create(at: directory / "link", pointingTo: directory / "plain")

                await #expect(throws: File.System.IO.Error.open(.path(.loop))) {
                    let descriptor = try await io.open(directory / "link", mode: .read, options: [.noFollow, .execClose])
                    await io.close(consume descriptor)
                }
                let descriptor = try await io.open(directory / "plain", mode: .read, options: [.noFollow, .execClose])
                await io.close(consume descriptor)
            }
        }

        @Test(arguments: Backend.available)
        func `truncate empties a file and append writes at its end`(backend: Backend) async throws {
            try await Self.withIO(backend) { io, directory in
                let path = directory / "file"
                let payload: [Byte] = ([0xDE, 0xAD, 0xBE, 0xEF] as [UInt8]).map(Byte.init(bitPattern:))
                for (options, size): (Kernel.File.Open.Options, UInt64) in [
                    ([.create, .execClose], 4),
                    ([.append, .execClose], 8),
                    ([.truncate, .execClose], 4),
                ] {
                    let descriptor = try await io.open(path, mode: .write, options: options)
                    _ = try await io.write(to: descriptor, from: payload.span)
                    await io.close(consume descriptor)
                    #expect(try await io.stat(path).size.underlying == size)
                }
            }
        }

        @Test(arguments: Backend.available)
        func `a read fills only what is free, and nothing is moved where nothing fits`(backend: Backend) async throws {
            try await Self.withIO(backend) { io, directory in
                let path = directory / "file"
                let payload = ([1, 2, 3, 4] as [UInt8]).map(Byte.init(bitPattern:))
                try File(path).write.atomic(payload.span)
                let descriptor = try await io.open(path, mode: .readWrite)
                #expect(try await io.write(to: descriptor, from: [Byte]().span) == 0)

                let storage = UnsafeMutableBufferPointer<Byte>.allocate(capacity: 3)
                defer { unsafe storage.deallocate() }
                var output = unsafe OutputSpan(buffer: storage, initializedCount: 0)
                output.append(Byte(bitPattern: 9))
                #expect(try await io.read(from: descriptor, into: &output) == 2)
                let isFull = output.isFull
                #expect(isFull)
                #expect(try await io.read(from: descriptor, into: &output) == 0)
                let count = unsafe output.finalize(for: storage)
                #expect(unsafe Array(storage.prefix(count)) == [Byte(bitPattern: 9), payload[0], payload[1]])
                await io.close(consume descriptor)
            }
        }

        @Test(arguments: Backend.available)
        func `a write to a descriptor opened for reading fails`(backend: Backend) async throws {
            try await Self.withIO(backend) { io, directory in
                let path = directory / "file"
                try await Self.create(path, 0o600, on: io)
                let descriptor = try await io.open(path, mode: .read)
                await #expect(throws: File.System.IO.Error.self) {
                    _ = try await io.write(to: descriptor, from: [Byte(bitPattern: 1)].span)
                }
                await io.close(consume descriptor)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `closing hands the descriptor to the capability`() async throws {
            let executor = Thread.Executor()
            defer { executor.shutdown() }
            let (closed, signal) = AsyncStream<Bool>.makeStream()
            let real: IO<File.System.IO.Capabilities> = .blocking(on: executor)
            let capabilities = File.System.IO.Capabilities(
                open: real.capabilities.open,
                close: { signal.yield($0.isValid) },
                read: real.capabilities.read,
                write: real.capabilities.write,
                stat: real.capabilities.stat
            )
            let io = IO(capabilities: capabilities, runner: real.runner)
            await io.close(try await io.open("/dev/null", mode: .read))
            signal.finish()
            #expect(await closed.reduce(into: []) { $0.append($1) } == [true])
        }

        @Test(.timeLimit(.minutes(1)), arguments: Backend.available)
        func `a read or stat that fails says which`(backend: Backend) async throws {
            try await Self.withIO(backend) { io, directory in
                await #expect {
                    _ = try await io.stat(directory / "missing")
                } throws: {
                    guard case .stat = $0 as? File.System.IO.Error else { return false }
                    return true
                }
                let descriptor = try await io.open(directory / "file", mode: .write, options: [.create, .execClose])
                let storage = UnsafeMutableBufferPointer<Byte>.allocate(capacity: 1)
                defer { unsafe storage.deallocate() }
                do throws(File.System.IO.Error) {
                    var output = unsafe OutputSpan(buffer: storage, initializedCount: 0)
                    _ = try await io.read(from: descriptor, into: &output)
                    Issue.record("the read did not fail")
                } catch {
                    switch (backend, error) {
                    case (.blocking, .read), (.completions, .platform(.EBADF)): break
                    default: Issue.record("\(error)")
                    }
                }
                await io.close(consume descriptor)
            }
        }

        #if os(Linux)
            @Test(.timeLimit(.minutes(1)))
            func `the default takes completions exactly where the kernel has them, and only they have slots`() async {
                let executor = Thread.Executor()
                defer { executor.shutdown() }
                let io: IO<File.System.IO.Capabilities> = .default(on: executor)
                #expect((io.capabilities.completion != nil) == Kernel.IO.Uring.isSupported)

                let blocking: IO<File.System.IO.Capabilities> = .blocking(on: executor)
                await #expect(throws: File.System.IO.Error.lease(.absent)) { try await blocking.register(slots: 1, size: 4096) }
            }

            @Test(.timeLimit(.minutes(1)), .enabled(if: Kernel.IO.Uring.isSupported))
            func `slots are registered once`() async throws {
                try await Self.withIO(.completions) { io, _ in
                    try await io.register(slots: 1, size: 4096)
                    await #expect(throws: File.System.IO.Error.lease(.kernel(.platform(.EBUSY)))) {
                        try await io.register(slots: 1, size: 4096)
                    }
                }
            }

            #if arch(x86_64) || arch(arm64)
                @Test(.timeLimit(.minutes(1)))
                func `the default blocks where the kernel has no completions`() async {
                    await #expect(processExitsWith: .success) {
                        let executor = Thread.Executor()
                        defer { executor.shutdown() }
                        let error = try Kernel.Fault.setup.error(.ENOSYS) {
                            let io: IO<File.System.IO.Capabilities> = .default(on: executor)
                            #expect(io.capabilities.completion == nil)
                        }
                        #expect(error == nil)
                    }
                }

                @Test(.timeLimit(.minutes(1)))
                func `the default blocks where the shared queue cannot be made`() async {
                    await #expect(processExitsWith: .success) {
                        let executor = Thread.Executor()
                        defer { executor.shutdown() }
                        let error = try Kernel.Fault.setup.error(.EMFILE, onCall: 1) {
                            let io: IO<File.System.IO.Capabilities> = .default(on: executor)
                            #expect(io.capabilities.completion == nil)
                        }
                        #expect(error == nil)
                    }
                }
            #endif
        #endif
    }
#endif
