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
    }
#endif
