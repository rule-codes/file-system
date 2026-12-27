#if os(Linux) && (arch(x86_64) || arch(arm64))
    #if canImport(Glibc)
        import Glibc
    #elseif canImport(Musl)
        import Musl
    #endif
    import File_System_Test_Support
    @_spi(Syscall) import Kernel
    import Testing

    @testable import File_System

    @Suite struct `File.Directory+Linux Tests` {
        private static let undecodable = File.Name(units: [0x62, 0xFF])

        private static func touch(_ path: File.Path) throws {
            try File.System.Write.Atomic.write([Byte](), to: path)
        }

        private static func bytes(_ name: [UInt8], in parent: File.Path) -> [CChar] {
            (Array(Swift.String(parent).utf8) + [0x2F] + name + [0]).map { CChar(bitPattern: $0) }
        }

        private static func kinds(_ entries: [File.Directory.Entry]) -> [Swift.String: File.Directory.Entry.Kind] {
            Dictionary(uniqueKeysWithValues: entries.map { (Swift.String(lossy: $0.name), $0.type) })
        }

        private static func names(_ entries: [File.Directory.Entry]) -> [Swift.String] {
            entries.map { Swift.String(lossy: $0.name) }.sorted()
        }

        @Test(
            .timeLimit(.minutes(1)),
            arguments: [
                (.open, .EACCES, .permission), (.open, .EMFILE, .tooManyOpenFiles),
                (.open, .EIO, .platform(.init(code: .EIO))), (.list, .EIO, .io), (.list, .EBADF, .platform(.init(code: .EBADF))),
            ] as [(Kernel.Fault, Error::Error.Code, Kernel.Directory.Error)]
        )
        func `a directory that cannot be read gives the kernel's reason`(
            fault: Kernel.Fault,
            code: Error::Error.Code,
            reason: Kernel.Directory.Error
        ) throws {
            try File.Directory.temporary { dir in
                let expected: File.Directory.Contents.Error =
                    switch reason {
                    case .permission: .permissionDenied(dir.path)
                    case .tooManyOpenFiles: .readFailed(errno: 0, message: "Too many open files")
                    case .io: .readFailed(errno: 0, message: "I/O error")
                    default: .readFailed(errno: code.posix ?? 0, message: "\(Error::Error(code: code))")
                    }
                let walk: File.Directory.Walk.Error =
                    if case .readFailed(let errno, let message) = expected {
                        .walkFailed(errno: errno, message: message)
                    } else {
                        .permissionDenied(dir.path)
                    }

                let listed = try fault.error(code) { _ = try dir.entries() }
                #expect(listed as? File.Directory.Contents.Error == expected)

                let walked = try fault.error(code) { _ = try dir.walk() }
                #expect(walked as? File.Directory.Walk.Error == walk)

                let iterated = try fault.error(code) {
                    var iterator = try File.Directory.Iterator.open(at: dir)
                    _ = try iterator.next()
                }
                #expect(iterated as? File.Directory.Iterator.Error == .directory(reason))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `every kind of entry is told apart, also where the file system leaves it out`() throws {
            try File.Directory.temporary { dir in
                try Self.touch(dir.path / "file")
                try File.System.Create.Directory.create(at: dir.path / "directory")
                try File.System.Link.Symbolic.create(at: dir.path / "link", pointingTo: dir.path / "directory")
                try File.System.Link.Symbolic.create(at: dir.path / "dangling", pointingTo: dir.path / "missing")
                #expect(unsafe mkfifo(Self.bytes(Array("fifo".utf8), in: dir.path), 0o600) == 0)
                let expected: [Swift.String: File.Directory.Entry.Kind] = [
                    "file": .file, "directory": .directory, "link": .symbolicLink, "dangling": .symbolicLink, "fifo": .other,
                ]

                #expect(Self.kinds(try dir.entries()) == expected)

                var iterated: [File.Directory.Entry] = []
                var iterator = try File.Directory.Iterator.open(at: dir)
                while let entry = try iterator.next() { iterated.append(entry) }
                iterator.close()
                #expect(Self.kinds(iterated) == expected)

                for (name, kind) in expected.merging(["missing": .other], uniquingKeysWith: { $1 }) {
                    let entry = Kernel.Directory.Entry(rawName: Array(name.utf8) + [0])
                    #expect(File.Directory.Entry(entry, parent: dir.path).type == kind)
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a walk follows links once, and only where it is asked to`() throws {
            try File.Directory.temporary { dir in
                let tree = dir.path / "tree"
                let outside = dir.path / "outside"
                for path in [tree, outside, outside / "deep"] { try File.System.Create.Directory.create(at: path) }
                try Self.touch(tree / "near")
                try Self.touch(outside / "deep" / "far")
                try File.System.Link.Symbolic.create(at: tree / "link", pointingTo: outside)
                try File.System.Link.Symbolic.create(at: tree / "loop", pointingTo: tree)
                try File.System.Link.Symbolic.create(at: tree / "dangling", pointingTo: dir.path / "missing")

                let walk = File.Directory(tree).walk
                #expect(Self.names(try walk()) == ["dangling", "link", "loop", "near"])
                #expect(Self.names(try walk(options: .init(followSymlinks: true))) == ["dangling", "deep", "far", "link", "loop", "near"])
                #expect(
                    Self.names(try walk(options: .init(depth: .one, followSymlinks: true))) == ["dangling", "deep", "link", "loop", "near"]
                )
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a break below a link ends the whole walk`() throws {
            try File.Directory.temporary { dir in
                let tree = dir.path / "tree"
                try File.System.Create.Directory.create(at: tree)
                for (outside, link) in [(dir.path / "a", tree / "a"), (dir.path / "b", tree / "b")] {
                    try File.System.Create.Directory.create(at: outside)
                    try Self.touch(outside / "file")
                    try File.System.Link.Symbolic.create(at: link, pointingTo: outside)
                }
                var files = 0
                try File.Directory(tree).walk.iterate(options: .init(followSymlinks: true)) { entry in
                    guard entry.type == .file else { return .continue }
                    files += 1
                    return .break
                }
                #expect(files == 1)
            }
        }

        @Test(.timeLimit(.minutes(1)), arguments: [false, true])
        func `a walk of a missing directory throws in every form`(followSymlinks: Bool) throws {
            try File.Directory.temporary { dir in
                let missing = dir.path / "missing"
                let walk = File.Directory(missing).walk
                let options = File.Directory.Walk.Options(followSymlinks: followSymlinks)
                #expect(throws: File.Directory.Walk.Error.pathNotFound(missing)) { try walk(options: options) }
                #expect(throws: File.Directory.Walk.Error.pathNotFound(missing)) { try walk.files(options: options) { _ in .continue } }
                #expect(throws: File.Directory.Walk.Error.pathNotFound(missing)) {
                    try walk.directories(options: options) { _ in .continue }
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a walk treats a name that is no text as its policy says`() throws {
            try File.Directory.temporary { dir in
                let nested = dir.path / "nested"
                try File.System.Create.Directory.create(at: nested)
                #expect(unsafe mkdir(Self.bytes([0x62, 0xFF], in: nested), 0o700) == 0)
                let context = File.Directory.Walk.Undecodable.Context(
                    parent: nested,
                    name: Self.undecodable,
                    type: .directory,
                    depth: .one
                )
                func options(_ policy: File.Directory.Walk.Undecodable.Policy) -> File.Directory.Walk.Options {
                    .init(onUndecodable: { found in
                        #expect(found == context)
                        return policy
                    })
                }

                #expect(try dir.walk(options: options(.skip)).map(\.name) == [File.Name(units: Array("nested".utf8))])
                #expect(try dir.walk(options: options(.emit)).map(\.name).contains(Self.undecodable))
                #expect(throws: File.Directory.Walk.Error.undecodableEntry(parent: nested, name: Self.undecodable)) {
                    try dir.walk(options: options(.stopAndThrow))
                }

                var directories: [File.Directory] = []
                try dir.walk.directories(options: options(.emit)) {
                    directories.append($0)
                    return .continue
                }
                #expect(directories == [File.Directory(nested)])
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a break at a name that is no text ends the walk`() throws {
            try File.Directory.temporary { dir in
                for byte in 0xFD...0xFF as ClosedRange<UInt8> {
                    #expect(unsafe mkdir(Self.bytes([byte], in: dir.path), 0o700) == 0)
                }
                var visited = 0
                try dir.walk.iterate(options: .init(onUndecodable: { _ in .emit })) { _ in
                    visited += 1
                    return .break
                }
                #expect(visited == 1)
            }
        }
    }
#endif
