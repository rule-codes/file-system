import File_System_Test_Support
import Kernel
import Testing

@testable import File_System

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#endif

private func byteChunks(_ chunks: [UInt8]...) -> [[Byte]] {
    chunks.map { $0.map(Byte.init(bitPattern:)) }
}

enum `File.System.Write.Streaming Tests` {}

extension `File.System.Write.Streaming Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Write.Streaming Tests`.Test.Unit {

    @Test(.timeLimit(.minutes(1)))
    func `Write multiple chunks and read back`() throws {
        try File.Directory.temporary { dir in
            let chunks: [[Byte]] = byteChunks(
                [72, 101, 108, 108, 111],
                [32],
                [87, 111, 114, 108, 100]
            )

            let filePath = dir.path / "test.txt"
            try File.System.Write.Streaming.write(chunks, to: filePath)

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([72, 101, 108, 108, 111, 32, 87, 111, 114, 108, 100] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Write empty chunks array`() throws {
        try File.Directory.temporary { dir in
            let chunks: [[Byte]] = []

            let filePath = dir.path / "test.txt"
            try File.System.Write.Streaming.write(chunks, to: filePath)

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData.isEmpty)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Write single chunk`() throws {
        try File.Directory.temporary { dir in
            let chunks: [[Byte]] = byteChunks([1, 2, 3, 4, 5])

            let filePath = dir.path / "test.txt"
            try File.System.Write.Streaming.write(chunks, to: filePath)

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([1, 2, 3, 4, 5] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Write chunks with empty chunk in middle`() throws {
        try File.Directory.temporary { dir in
            let chunks: [[Byte]] = byteChunks(
                [1, 2, 3],
                [],
                [4, 5, 6]
            )

            let filePath = dir.path / "test.txt"
            try File.System.Write.Streaming.write(chunks, to: filePath)

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([1, 2, 3, 4, 5, 6] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Write large file in chunks`() throws {
        try File.Directory.temporary { dir in

            let chunkSize = 64 * 1024
            let chunks: [[Byte]] = (0..<4).map { i in
                [Byte](repeating: Byte(bitPattern: UInt8(truncatingIfNeeded: i)), count: chunkSize)
            }

            let filePath = dir.path / "test.bin"
            try File.System.Write.Streaming.write(chunks, to: filePath)

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData.count == 4 * chunkSize)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Write from lazy sequence`() throws {
        try File.Directory.temporary { dir in

            let lazyChunks = (0..<3).lazy.map { i -> [Byte] in
                [Byte](repeating: Byte(bitPattern: UInt8(i)), count: 10)
            }

            let filePath = dir.path / "test.bin"
            try File.System.Write.Streaming.write(lazyChunks, to: filePath)

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData.count == 30)
            #expect(readData[0..<10] == ArraySlice([Byte](repeating: Byte(bitPattern: 0), count: 10)))
            #expect(readData[10..<20] == ArraySlice([Byte](repeating: Byte(bitPattern: 1), count: 10)))
            #expect(readData[20..<30] == ArraySlice([Byte](repeating: Byte(bitPattern: 2), count: 10)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Atomic write (default) creates file`() throws {
        try File.Directory.temporary { dir in
            let chunks: [[Byte]] = byteChunks([1, 2, 3])
            let filePath = dir.path / "test.txt"

            try File.System.Write.Streaming.write(chunks, to: filePath)

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Atomic write with explicit options`() throws {
        try File.Directory.temporary { dir in
            let chunks: [[Byte]] = byteChunks([4, 5, 6])
            let filePath = dir.path / "test.txt"

            let options = File.System.Write.Streaming.Options(
                commit: .atomic(.init(durability: .full))
            )
            try File.System.Write.Streaming.write(chunks, to: filePath, options: options)

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([4, 5, 6] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Direct write creates file`() throws {
        try File.Directory.temporary { dir in
            let chunks: [[Byte]] = byteChunks([7, 8, 9])
            let filePath = dir.path / "test.txt"

            let options = File.System.Write.Streaming.Options(
                commit: .direct(.init(strategy: .truncate))
            )
            try File.System.Write.Streaming.write(chunks, to: filePath, options: options)

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([7, 8, 9] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Atomic noClobber prevents overwrite`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"

            try File.System.Write.Streaming.write(byteChunks([1, 2, 3]), to: filePath)

            let options = File.System.Write.Streaming.Options(
                commit: .atomic(.init(strategy: .noClobber))
            )
            #expect(throws: File.System.Write.Streaming.Error.self) {
                try File.System.Write.Streaming.write(byteChunks([4, 5, 6]), to: filePath, options: options)
            }

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Direct create strategy prevents overwrite`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"

            let createOptions = File.System.Write.Streaming.Options(
                commit: .direct(.init(strategy: .truncate))
            )
            try File.System.Write.Streaming.write(
                byteChunks([1, 2, 3]),
                to: filePath,
                options: createOptions
            )

            let options = File.System.Write.Streaming.Options(
                commit: .direct(.init(strategy: .create))
            )
            #expect(throws: File.System.Write.Streaming.Error.self) {
                try File.System.Write.Streaming.write(byteChunks([4, 5, 6]), to: filePath, options: options)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Direct truncate replaces existing`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"

            try File.System.Write.Streaming.write(byteChunks([1, 2, 3]), to: filePath)

            let options = File.System.Write.Streaming.Options(
                commit: .direct(.init(strategy: .truncate))
            )
            try File.System.Write.Streaming.write(byteChunks([4, 5, 6, 7]), to: filePath, options: options)

            let readData = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([4, 5, 6, 7] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `parentNotFound error for invalid path`() throws {
        try File.Directory.temporary { dir in
            let chunks: [[Byte]] = byteChunks([1, 2, 3])
            #expect(throws: File.System.Write.Streaming.Error.self) {
                try File.System.Write.Streaming.write(chunks, to: dir.path / "missing" / "file.txt")
            }
            let left = try File.Directory.Contents.list(at: dir)
            #expect(left.isEmpty)
        }
    }

    @Test
    func `parentVerificationFailed error description`() {
        let error = File.System.Write.Streaming.Error.parentVerificationFailed(
            path: "/nonexistent/parent",
            code: .posix(2),
            message: "No such file or directory"
        )
        #expect(error.description.contains("Parent directory"))
    }

    @Test
    func `destinationExists error description`() {
        let error = File.System.Write.Streaming.Error.destinationExists(
            path: "/tmp/existing.txt"
        )
        #expect(error.description.contains("already exists"))
    }

    @Test
    func `writeFailed error description`() {
        let error = File.System.Write.Streaming.Error.writeFailed(
            bytesWritten: 100,
            code: .posix(28),
            message: "No space left on device"
        )
        #expect(error.description.contains("Write failed"))
        #expect(error.description.contains("100"))
    }

    @Test
    func `Default options use atomic commit`() {
        let options = File.System.Write.Streaming.Options()
        if case .atomic = options.commit {

        } else {
            Issue.record("Default commit should be atomic")
        }
    }

    @Test
    func `Direct.Options default values`() {
        let options = File.System.Write.Streaming.Direct.Options()
        #expect(options.strategy == .truncate)
        #expect(options.durability == .full)
    }

    @Test
    func `Direct.Options custom values`() {
        let options = File.System.Write.Streaming.Direct.Options(
            strategy: .create,
            durability: .dataOnly
        )
        #expect(options.strategy == .create)
        #expect(options.durability == .dataOnly)
    }

    @Test
    func `Atomic.Options default values`() {
        let options = File.System.Write.Streaming.Atomic.Options()
        #expect(options.strategy == .replaceExisting)
        #expect(options.durability == .full)
    }

    @Test
    func `Atomic.Options custom values`() {
        let options = File.System.Write.Streaming.Atomic.Options(
            strategy: .noClobber,
            durability: .dataOnly
        )
        #expect(options.strategy == .noClobber)
        #expect(options.durability == .dataOnly)
    }

    @Test
    func `durabilityNotGuaranteed error description`() {
        let error = File.System.Write.Streaming.Error.durabilityNotGuaranteed(
            path: "/tmp/test.txt",
            reason: "Task was cancelled"
        )
        #expect(error.description.contains("durability not guaranteed"))
        #expect(error.description.contains("cancelled"))
    }

    @Test
    func `directorySyncFailedAfterCommit error description`() {
        let error = File.System.Write.Streaming.Error.directorySyncFailedAfterCommit(
            path: "/tmp/test.txt",
            code: .posix(5),
            message: "I/O error"
        )
        #expect(error.description.contains("Directory sync failed after commit"))
        #expect(error.description.contains("I/O error"))
    }
}

extension `File.System.Write.Streaming Tests`.Test.Integration {

    #if !os(Windows)
        @Test(.timeLimit(.minutes(1)))
        func `Atomic streaming write keeps the replaced file's permissions`() throws {
            try File.Directory.temporary { dir in
                let filePath = dir.path / "kept.txt"
                try File.System.Write.Streaming.write(byteChunks([1, 2, 3]), to: filePath)
                let restricted: File.System.Metadata.Permissions = [.owner.read, .owner.write]
                try File.System.Metadata.Permissions.set(restricted, at: filePath)

                try File.System.Write.Streaming.write(byteChunks([4, 5, 6]), to: filePath)

                #expect(try File.System.Metadata.Permissions(at: filePath) == restricted)
            }
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `createIntermediates creates directories with execute bit`() throws {
        try File.Directory.temporary { dir in
            let nested = dir.path / "subdir" / "file.txt"

            try File.System.Write.Streaming.write(byteChunks([1, 2, 3]), to: nested, intermediates: .created)

            let readData = try File.System.Read.Full.read(from: nested) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)))

            let parentPath = dir.path / "subdir"
            let permissions = try File.System.Metadata.Permissions(at: parentPath)
            #expect(
                permissions.contains(.owner.execute),
                "Created directory must have owner execute bit for traversal"
            )
            #expect(
                permissions.contains(.owner.read),
                "Created directory must have owner read bit for listing"
            )
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `createIntermediates allows subsequent file creation in same directory`() throws {
        try File.Directory.temporary { dir in
            let first = dir.path / "newdir" / "first.txt"
            let second = dir.path / "newdir" / "second.txt"

            try File.System.Write.Streaming.write(byteChunks([1]), to: first, intermediates: .created)
            try File.System.Write.Streaming.write(byteChunks([2]), to: second, intermediates: .created)

            let firstData = try File.System.Read.Full.read(from: first) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            let secondData = try File.System.Read.Full.read(from: second) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(firstData == ([1] as [UInt8]).map(Byte.init(bitPattern:)))
            #expect(secondData == ([2] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `createIntermediates creates multiple levels of directories`() throws {
        try File.Directory.temporary { dir in
            let nested = dir.path / "a" / "b" / "c" / "file.txt"

            try File.System.Write.Streaming.write(byteChunks([1, 2, 3]), to: nested, intermediates: .created)

            let readData = try File.System.Read.Full.read(from: nested) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `default createIntermediates false throws for missing parent`() throws {
        try File.Directory.temporary { dir in
            let nested = dir.path / "nonexistent" / "file.txt"

            #expect(throws: File.System.Write.Streaming.Error.self) {
                try File.System.Write.Streaming.write(byteChunks([1, 2, 3]), to: nested)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `createIntermediates preserves existing directories`() throws {
        try File.Directory.temporary { dir in
            let subdir = dir.path / "existing"
            try File.System.Create.Directory.create(at: subdir)
            let existingFile = subdir / "old.txt"
            try File.System.Write.Streaming.write(byteChunks([1]), to: existingFile)

            let newFile = subdir / "new.txt"
            try File.System.Write.Streaming.write(byteChunks([2]), to: newFile, intermediates: .created)

            let oldData = try File.System.Read.Full.read(from: existingFile) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            let newData = try File.System.Read.Full.read(from: newFile) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(oldData == ([1] as [UInt8]).map(Byte.init(bitPattern:)))
            #expect(newData == ([2] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `createIntermediates works with noClobber strategy`() throws {
        try File.Directory.temporary { dir in
            let nested = dir.path / "a" / "b" / "file.txt"
            let options = File.System.Write.Streaming.Options(
                commit: .atomic(.init(strategy: .noClobber))
            )

            try File.System.Write.Streaming.write(byteChunks([1, 2, 3]), to: nested, intermediates: .created, options: options)

            let readData = try File.System.Read.Full.read(from: nested) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `createIntermediates is independent of Options`() throws {
        try File.Directory.temporary { dir in

            let configurations: [(File.System.Write.Streaming.Options, File.Path.Component)] = try [
                (.init(commit: .atomic(.init(durability: .full))), File.Path.Component("atomic-full")),
                (
                    .init(commit: .atomic(.init(strategy: .noClobber, durability: .dataOnly))),
                    File.Path.Component("atomic-noClobber-dataOnly")
                ),
                (.init(commit: .direct(.init(strategy: .truncate))), File.Path.Component("direct-truncate")),
            ]

            for (options, name) in configurations {
                let nested = dir.path / name / "file.txt"
                try File.System.Write.Streaming.write(byteChunks([1]), to: nested, intermediates: .created, options: options)

                let readData = try File.System.Read.Full.read(from: nested) {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
                #expect(readData == ([1] as [UInt8]).map(Byte.init(bitPattern:)), "Failed for configuration: \(name)")
            }
        }
    }
}

#if os(Linux)
    extension `File.System.Write.Streaming Tests`.Test.Unit {

        @Test(.timeLimit(.minutes(1)))
        func `a streaming write writes to the path's own bytes`() throws {
            try File.Directory.temporary { directory in
                let name: [UInt8] = [0x66, 0xFF]
                let path = directory.path / File.Path.Component(unchecked: name.span)
                let bytes: [Byte] = [Byte(1)]

                try File.System.Write.Streaming.write(bytes, to: path)

                #expect(File.System.Stat.exists(at: path))
            }
        }
    }
#endif

#if os(Linux) || os(macOS)
    extension `File.System.Write.Streaming Tests`.Test.Integration {

        @Test(.timeLimit(.minutes(1)))
        func `a streaming write that replaces a closed file stays closed while it is written`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "closed"
                try File.System.Write.Atomic.write(
                    [Byte(bitPattern: 65)],
                    to: path,
                    options: .init(permissions: [.owner.read, .owner.write])
                )

                let context = try File.System.Write.Streaming.open(path: path, options: .init())
                defer { File.System.Write.Streaming.cleanup(context) }
                guard let temporary = context.destination.temporary else {
                    Issue.record("an atomic write has a temporary file")
                    return
                }
                #expect(try File.System.Metadata.Permissions(at: temporary).rawValue & 0o777 == 0o600)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a streaming write over a link does not take the link's permissions`() async {
            await #expect(processExitsWith: .success) {
                _ = umask(0o022)
                try File.Directory.temporary { dir in
                    let target = dir.path / "target"
                    let link = dir.path / "link"
                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: target)
                    try File.System.Link.Symbolic.create(at: link, pointingTo: target)

                    try File.System.Write.Streaming.write([Byte(bitPattern: 66)], to: link)

                    #expect(try File.System.Metadata.Permissions(at: link).rawValue & 0o777 == 0o644)
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a streaming write creates a file with the default permissions less the umask`() async {
            await #expect(processExitsWith: .success) {
                _ = umask(0o022)
                try File.Directory.temporary { dir in
                    let content: [Byte] = [Byte(bitPattern: 65)]
                    let atomic = dir.path / "atomic"
                    try File.System.Write.Streaming.write(content, to: atomic)
                    #expect(try File.System.Metadata.Permissions(at: atomic).rawValue & 0o777 == 0o644)

                    let direct = dir.path / "direct"
                    try File.System.Write.Streaming.write(content, to: direct, options: .init(commit: .direct(.init())))
                    #expect(try File.System.Metadata.Permissions(at: direct).rawValue & 0o777 == 0o644)

                    _ = umask(0o077)
                    let closed = dir.path / "closed"
                    try File.System.Write.Streaming.write(content, to: closed)
                    #expect(try File.System.Metadata.Permissions(at: closed).rawValue & 0o777 == 0o600)
                }
            }
        }
    }
#endif

#if !os(Windows)
    extension `File.System.Write.Streaming Tests`.Test.Integration {

        @Test(.timeLimit(.minutes(1)))
        func `a directory in the way of a streaming write`() throws {
            try File.Directory.temporary { dir in
                let content: [Byte] = [Byte(bitPattern: 65)]
                let path = dir.path / "taken"
                try File.System.Create.Directory.create(at: path)

                let atomic = #expect(throws: File.System.Write.Streaming.Error.self) {
                    try File.System.Write.Streaming.write(content, to: path)
                }
                guard case .renameFailed(_, _, let renameCode, _) = atomic else {
                    Issue.record("\(String(describing: atomic))")
                    return
                }
                #expect(renameCode == .EISDIR)

                let direct = #expect(throws: File.System.Write.Streaming.Error.self) {
                    try File.System.Write.Streaming.write(content, to: path, options: .init(commit: .direct(.init())))
                }
                guard case .fileCreationFailed(_, let openCode, _) = direct else {
                    Issue.record("\(String(describing: direct))")
                    return
                }
                #expect(openCode == .EISDIR)
            }
        }
    }
#endif

#if os(Linux)
    extension `File.System.Write.Streaming Tests`.Test.Integration {

        @Test(.timeLimit(.minutes(1)))
        func `a streaming write to a full disk`() {
            let content: [Byte] = [Byte(bitPattern: 65)]
            let full: File.Path = "/dev/full"

            let error = #expect(throws: File.System.Write.Streaming.Error.self) {
                try File.System.Write.Streaming.write(
                    content,
                    to: full,
                    options: .init(commit: .direct(.init(durability: .none)))
                )
            }
            guard case .writeFailed(_, let code, _) = error else {
                Issue.record("\(String(describing: error))")
                return
            }
            #expect(code == .ENOSPC)
        }
    }
#endif

extension `File.System.Write.Streaming Tests`.Test.`Edge Case` {

    enum Stop: Swift.Error { case early }

    @Test(.timeLimit(.minutes(1)), arguments: [-1, 5, Int.min, Int.max])
    func `a fill that reports a count its buffer cannot hold fails and leaves no file`(produced: Int) throws {
        try File.Directory.temporary { dir in
            var buffer = [Byte](repeating: Byte(bitPattern: 0), count: 4)
            let error = #expect(throws: File.System.Write.Streaming.Error.invalidFillResult(produced: produced, capacity: 4)) {
                try File.System.Write.Streaming.write(to: dir.path / "file", using: &buffer) { _ in produced }
            }
            #expect(error?.description == "Fill closure returned \(produced) bytes but buffer capacity is 4")
            let left = try File.Directory.Contents.list(at: dir)
            #expect(left.isEmpty)
        }
    }

    @Test(.timeLimit(.minutes(1))) func `a fill that throws fails with its error and leaves no file`() throws {
        try File.Directory.temporary { dir in
            var buffer = [Byte](repeating: Byte(bitPattern: 0), count: 4)
            let error = #expect(throws: File.System.Write.Streaming.Error.userError(message: "early")) {
                try File.System.Write.Streaming.write(to: dir.path / "file", using: &buffer) { _ throws(Stop) in throw .early }
            }
            #expect(error?.description == "User-provided closure failed: early")
            let left = try File.Directory.Contents.list(at: dir)
            #expect(left.isEmpty)
        }
    }

    @Test(.timeLimit(.minutes(1))) func `a slice is written, its missing parent made when asked`() throws {
        try File.Directory.temporary { dir in
            let bytes = ([1, 2, 3, 4] as [UInt8]).map(Byte.init(bitPattern:))
            let path = dir.path / "made" / "file"
            #expect(throws: File.System.Write.Streaming.Error.self) {
                try File.System.Write.Streaming.write(bytes[1..<3], to: path)
            }
            try File.System.Write.Streaming.write(bytes[1..<3], to: path, intermediates: .created)
            #expect(try File(path).read.bytes() == Array(bytes[1..<3]))
        }
    }

    @Test(.timeLimit(.minutes(1))) func `a destination without a name cannot be written`() {
        let error = #expect(throws: File.System.Write.Streaming.Error.self) {
            try File.System.Write.Streaming.write([Byte(bitPattern: 65)], to: "/" as File.Path)
        }
        guard case .fileCreationFailed(let path, .invalid, _) = error else {
            Issue.record("\(String(describing: error))")
            return
        }
        #expect(path == "/")
    }

    #if os(Linux)
        private static let direct = File.System.Write.Streaming.Options(commit: .direct(.init(durability: .none)))

        @Test(.timeLimit(.minutes(1))) func `a full device fails the write with its code, whichever way the bytes come`() throws {
            let full: File.Path = "/dev/full"
            let byte = [Byte(bitPattern: 65)]
            let expected = File.System.Write.Streaming.Error.self
            var buffer = byte
            let errors = [
                #expect(throws: expected) { try File.System.Write.Streaming.write(byte, to: full, options: Self.direct) },
                #expect(throws: expected) { try File.System.Write.Streaming.write([byte, byte], to: full, options: Self.direct) },
                #expect(throws: expected) { try File.System.Write.Streaming.write(to: full, using: &buffer, options: Self.direct) { _ in 1 } },
            ]
            for error in errors {
                guard case .writeFailed(0, .ENOSPC, _) = error else {
                    Issue.record("\(String(describing: error))")
                    continue
                }
            }
        }

        @Test(.timeLimit(.minutes(1)), arguments: [File.System.Write.Durability.full, .dataOnly])
        func `a device that cannot be flushed fails the commit`(durability: File.System.Write.Durability) {
            let options = File.System.Write.Streaming.Options(commit: .direct(.init(durability: durability)))
            var buffer = [Byte(bitPattern: 65)]
            let error = #expect(throws: File.System.Write.Streaming.Error.self) {
                try File.System.Write.Streaming.write(to: "/dev/null" as File.Path, using: &buffer, options: options) { _ in 0 }
            }
            guard case .syncFailed(.EINVAL, let message) = error else {
                Issue.record("\(String(describing: error))")
                return
            }
            #expect(error?.description == "Sync failed: \(message) (\(Error::Error.Code.EINVAL))")
        }
    #endif
}

extension `File.System.Write.Streaming Tests`.Test.`Edge Case` {
    @Test(.timeLimit(.minutes(1)))
    func `a missing parent is made for every form of the bytes`() throws {
        try File.Directory.temporary { dir in
            let bytes = [Byte(bitPattern: 65)]
            var buffer = bytes
            var isFilled = false
            try File.System.Write.Streaming.write(bytes, to: dir.path / "a" / "file", intermediates: .created)
            try File.System.Write.Streaming.write(bytes.span, to: dir.path / "b" / "file", intermediates: .created)
            try File.System.Write.Streaming.write([bytes], to: dir.path / "c" / "file", intermediates: .created)
            try File.System.Write.Streaming.write(to: dir.path / "d" / "file", using: &buffer, intermediates: .created) { _ in
                defer { isFilled = true }
                return isFilled ? 0 : 1
            }
            for parent in [dir.path / "a", dir.path / "b", dir.path / "c", dir.path / "d"] {
                #expect(try File(parent / "file").read.bytes() == bytes)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a direct write that must create makes a new file, and refuses one that is there`() throws {
        try File.Directory.temporary { dir in
            let options = File.System.Write.Streaming.Options(commit: .direct(.init(strategy: .create)))
            let path = dir.path / "file"
            let first = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Streaming.write(first, to: path, options: options)
            #expect(throws: File.System.Write.Streaming.Error.destinationExists(path: path)) {
                try File.System.Write.Streaming.write([Byte(bitPattern: 9)], to: path, options: options)
            }
            #expect(try File(path).read.bytes() == first)

            try File.System.Write.Streaming.write([Byte(bitPattern: 9)], to: path, options: .init(commit: .direct(.init(strategy: .truncate))))
            #expect(try File(path).read.bytes() == [Byte(bitPattern: 9)])
        }
    }

    #if !os(Windows)
        @Test(.timeLimit(.minutes(1)))
        func `a replaced file keeps permissions that differ from a new file's`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                let bytes = [Byte(bitPattern: 65)]
                try File.System.Write.Atomic.write(bytes, to: path)
                try File.System.Metadata.Permissions.set([.owner.read, .owner.write, .group.write], at: path)
                try File.System.Write.Streaming.write(bytes, to: path)
                #expect(try File.System.Metadata.Permissions(at: path) == [.owner.read, .owner.write, .group.write])
                try File.System.Write.Atomic.write(bytes, to: path)
                #expect(try File.System.Metadata.Permissions(at: path) == [.owner.read, .owner.write, .group.write])
            }
        }
    #endif
}
