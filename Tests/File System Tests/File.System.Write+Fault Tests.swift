#if os(Linux) && (arch(x86_64) || arch(arm64))
    import File_System_Test_Support
    import Kernel
    import Testing
    import Time

    @testable import File_System

    @Suite struct `File.System.Write+Fault Tests` {
        private static let old = [Byte](utf8: "old")
        private static let new = [Byte](utf8: "new")

        private static func names(in dir: File.Directory) throws -> [Swift.String] {
            try File.Directory.Contents.names(at: dir).map { Swift.String(lossy: $0) }
        }

        @Test(
            .timeLimit(.minutes(1)),
            arguments: [
                (.write, .full, []), (.flush, .full, []), (.flushData, .dataOnly, []), (.close, .none, []), (.random, .none, []),
                (.permissions, .none, .permissions), (.times, .none, .timestamps),
                (.attributes, .none, .extendedAttributes), (.attribute, .none, .extendedAttributes),
            ] as [(Kernel.Fault, File.System.Write.Durability, File.System.Write.Atomic.Preservation)]
        )
        func `a step of an atomic write that fails leaves the old file alone and nothing beside it`(
            fault: Kernel.Fault,
            durability: File.System.Write.Durability,
            preservation: File.System.Write.Atomic.Preservation
        ) throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                try File.System.Write.Atomic.write(Self.old, to: path)
                try File.System.Metadata.Attributes.set("user.example", to: Self.old.span, at: path)
                let error = try fault.error(.EIO) {
                    try File.System.Write.Atomic.write(Self.new, to: path, options: .init(durability: durability, preservation: preservation))
                }
                let code = Error::Error.Code.EIO
                switch (fault, error as? File.System.Write.Atomic.Error) {
                case (.write, .writeFailed(0, 3, code, _)), (.flush, .syncFailed(code, _)), (.flushData, .syncFailed(code, _)),
                    (.close, .closeFailed(code, _)), (.random, .randomGenerationFailed(code, _, _)),
                    (.permissions, .metadataPreservationFailed("fchmod", code, _)), (.times, .metadataPreservationFailed("futimens", code, _)),
                    (.attributes, .metadataPreservationFailed("listxattr", code, _)), (.attribute, .metadataPreservationFailed("xattr", code, _)):
                    break

                default:
                    Issue.record("\(fault): \(String(describing: error))")
                }
                #expect(try File(path).read.bytes() == Self.old)
                #expect(try Self.names(in: dir) == ["file"])
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `an owner that cannot be kept fails a strict write alone`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                for isStrict in [true, false] {
                    try File.System.Write.Atomic.write(Self.old, to: path)
                    let error = try Kernel.Fault.owner.error(.EPERM) {
                        try File.System.Write.Atomic.write(Self.new, to: path, options: .init(ownership: .preserve(strict: isStrict)))
                    }
                    if isStrict {
                        guard case .metadataPreservationFailed("fchown", .EPERM, _) = error as? File.System.Write.Atomic.Error else {
                            Issue.record("\(String(describing: error))")
                            continue
                        }
                    } else {
                        #expect(error == nil)
                    }
                    #expect(try File(path).read.bytes() == (isStrict ? Self.old : Self.new))
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a file system without attributes is written all the same`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                try File.System.Write.Atomic.write(Self.old, to: path)
                let error = try Kernel.Fault.attributes.error(.ENOTSUP) {
                    try File.System.Write.Atomic.write(Self.new, to: path, options: .init(preservation: .extendedAttributes))
                }
                #expect(error == nil)
                #expect(try File(path).read.bytes() == Self.new)
            }
        }

        @Test(.timeLimit(.minutes(1)), arguments: [File.System.Write.Durability.full, .dataOnly, .none])
        func `only a full write flushes its folder, and says so when that fails after the file is in place`(durability: File.System.Write.Durability) throws {
            try File.Directory.temporary { dir in
                let isFull = durability == .full
                let atomic = dir.path / "atomic"
                let first = try Kernel.Fault.open.error(.EIO) {
                    try File.System.Write.Atomic.write(Self.new, to: atomic, options: .init(durability: durability))
                }
                #expect((first as? File.System.Write.Atomic.Error)?.code == (isFull ? .EIO : nil))
                if case .directorySyncFailedAfterCommit(dir.path, _, _) = first as? File.System.Write.Atomic.Error {} else { #expect(!isFull) }
                #expect(try File(atomic).read.bytes() == Self.new)

                let streaming = dir.path / "streaming"
                let second = try Kernel.Fault.open.error(.EIO) {
                    try File.System.Write.Streaming.write(Self.new, to: streaming, options: .init(commit: .atomic(.init(durability: durability))))
                }
                if case .directorySyncFailedAfterCommit(dir.path, .EIO, _) = second as? File.System.Write.Streaming.Error {
                    #expect(isFull)
                } else {
                    #expect(!isFull && second == nil)
                }
                #expect(try File(streaming).read.bytes() == Self.new)
                #expect(try Set(Self.names(in: dir)) == ["atomic", "streaming"])
            }
        }

        @Test(.timeLimit(.minutes(1)), arguments: [Kernel.Fault.write, .flush, .random, .permissions])
        func `a step of a streaming write that fails leaves the old file alone and nothing beside it`(fault: Kernel.Fault) throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                try File.System.Write.Atomic.write(Self.old, to: path)
                let code = Error::Error.Code.EIO
                for write in [
                    { try File.System.Write.Streaming.write(Self.new, to: path) },
                    { try File.System.Write.Streaming.write([Self.new], to: path) },
                    {
                        var buffer = Self.new
                        var left = [buffer.count, 0]
                        try File.System.Write.Streaming.write(to: path, using: &buffer) { _ in left.removeFirst() }
                    },
                ] as [() throws -> Void] {
                    let error = try fault.error(code, in: write)
                    switch (fault, error as? File.System.Write.Streaming.Error) {
                    case (.write, .writeFailed(0, code, _)), (.flush, .syncFailed(code, _)), (.random, .randomGenerationFailed(code, _)),
                        (.permissions, .fileCreationFailed(_, code, _)):
                        break

                    default:
                        Issue.record("\(fault): \(String(describing: error))")
                    }
                    #expect(try File(path).read.bytes() == Self.old)
                    #expect(try Self.names(in: dir) == ["file"])
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a write that takes no byte ends as an error, not a loop`() throws {
            let zero = Error::Error.Code.posix(0)
            let null: File.Path = "/dev/null"
            let direct = File.System.Write.Streaming.Options(commit: .direct(.init(durability: .none)))
            let streaming = try Kernel.Fault.write.error(zero) { try File.System.Write.Streaming.write(Self.new, to: null, options: direct) }
            #expect(streaming as? File.System.Write.Streaming.Error == .writeFailed(bytesWritten: 0, code: .io, message: "write returned 0"))
            let append = try Kernel.Fault.write.error(zero) { try File.System.Write.Append.append(Self.new.span, to: null) }
            #expect(append as? File.System.Write.Append.Error == .shortWrite(written: 0, expected: 3))
            let handle = try Kernel.Fault.write.error(zero) {
                var handle = try File.Handle.open(null, mode: .write)
                try handle.write(Self.new.span)
            }
            #expect(handle as? File.Handle.Error == .shortWrite(written: 0, expected: 3))
        }

        @Test(.timeLimit(.minutes(1)))
        func `a flush or a close that fails is told to the holder of the handle`() throws {
            let flush = try Kernel.Fault.flush.error(.EIO) {
                var handle = try File.Handle.open("/dev/null", mode: .write)
                try handle.sync()
            }
            #expect(flush is Kernel.File.Flush.Error)
            let handle = try Kernel.Fault.close.error(.EIO) { try File.Handle.open("/dev/null", mode: .write).close() }
            #expect(handle is Kernel.Close.Error)
            let descriptor = try Kernel.Fault.close.error(.EIO) { try File.Descriptor.open("/dev/null", mode: .write).close() }
            #expect(descriptor is Kernel.Close.Error)
        }

        @Test(.timeLimit(.minutes(1)))
        func `a read says which step failed`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                try File.System.Write.Atomic.write(Self.old, to: path)
                let cause = Error::Error.Code.EIO
                let stat = try Kernel.Fault.stat.error(cause) { _ = try File(path).read.bytes() }
                guard case .stat = stat as? File.System.Read.Full.Error else {
                    Issue.record("\(String(describing: stat))")
                    return
                }
                let read = try Kernel.Fault.pread.error(cause) { _ = try File(path).read.bytes() }
                guard case .read = read as? File.System.Read.Full.Error else {
                    Issue.record("\(String(describing: read))")
                    return
                }
                let open = try Kernel.Fault.open.error(cause) { _ = try File(path).read.bytes() }
                #expect(open as? File.System.Read.Full.Error == .open(.platform(Error::Error(code: cause))))
                let range = try Kernel.Fault.stat.error(cause) {
                    let bytes = try File(path).read.bytes(from: .init(1), count: .init(9))
                    #expect(bytes == [Byte](utf8: "ld"))
                }
                #expect(range == nil)
            }
        }
    }
#endif
