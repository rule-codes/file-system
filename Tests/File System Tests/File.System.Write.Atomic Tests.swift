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

extension `File.System.Write.Atomic Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Write.Atomic Tests`.Test.Unit {

    @Test(.timeLimit(.minutes(1)))
    func `Write and read back bytes`() throws {
        try File.Directory.temporary { dir in
            let testData: [Byte] = ([72, 101, 108, 108, 111] as [UInt8]).map(Byte.init(bitPattern:))
            let path = dir.path / "test.txt"

            try File.System.Write.Atomic.write(testData, to: path)

            let readData = try File.System.Read.Full.read(from: path) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == testData)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Write empty file`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "empty.txt"

            let empty: [Byte] = []
            try File.System.Write.Atomic.write(empty, to: path)

            let readData = try File.System.Read.Full.read(from: path) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData.isEmpty)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Write binary data`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "test.bin"
            let binaryData: [Byte] = ([0x00, 0x01, 0xFF, 0xFE, 0x7F, 0x80] as [UInt8]).map(Byte.init(bitPattern:))

            try File.System.Write.Atomic.write(binaryData, to: path)

            let readData = try File.System.Read.Full.read(from: path) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == binaryData)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Write large file`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "large.txt"

            let largeData = [Byte](repeating: Byte(bitPattern: 0xAB), count: 64 * 1024)

            try File.System.Write.Atomic.write(largeData, to: path)

            let readData = try File.System.Read.Full.read(from: path) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == largeData)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Invalid path - empty`() {
        let emptyPath: Swift.String = ""
        #expect(throws: File.Path.Error.self) {
            try File.System.Write.Atomic.write(([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)), to: try File.Path(emptyPath))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Invalid path - contains control characters`() {
        let invalidPath: Swift.String = "/tmp/test\0file.txt"
        #expect(throws: File.Path.Error.self) {
            try File.System.Write.Atomic.write(([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)), to: try File.Path(invalidPath))
        }
    }

    #if !os(Windows)

        @Test(.timeLimit(.minutes(1)))
        func `Replace existing file (default strategy)`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "replace.txt"

                try File.System.Write.Atomic.write(([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)), to: path)

                let newData: [Byte] = ([4, 5, 6, 7, 8] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(newData, to: path)

                let readData = try File.System.Read.Full.read(from: path) {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
                #expect(readData == newData)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Replace with explicit replaceExisting strategy`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "explicit.txt"

                try File.System.Write.Atomic.write(([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)), to: path)

                let options = File.System.Write.Atomic.Options(strategy: .replaceExisting)
                let newData: [Byte] = ([7, 8, 9] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(newData, to: path, options: options)

                let readData = try File.System.Read.Full.read(from: path) {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
                #expect(readData == newData)
            }
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `NoClobber strategy prevents overwrite`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "noclobber.txt"

            try File.System.Write.Atomic.write(([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)), to: path)

            let options = File.System.Write.Atomic.Options(strategy: .noClobber)
            #expect(throws: File.System.Write.Atomic.Error.self) {
                try File.System.Write.Atomic.write(([4, 5, 6] as [UInt8]).map(Byte.init(bitPattern:)), to: path, options: options)
            }

            let readData = try File.System.Read.Full.read(from: path) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `NoClobber allows writing to new file`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "newfile.txt"

            let options = File.System.Write.Atomic.Options(strategy: .noClobber)
            let data: [Byte] = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(data, to: path, options: options)

            let readData = try File.System.Read.Full.read(from: path) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == data)
        }
    }

    @Test
    func `Options default values`() {
        let options = File.System.Write.Atomic.Options()
        #expect(options.strategy == .replaceExisting)
        #expect(options.preservation == .permissions)
        #expect(options.ownership == .ignore)
    }

    @Test
    func `Options custom values`() {
        let options = File.System.Write.Atomic.Options(
            strategy: .noClobber,
            preservation: [.timestamps, .extendedAttributes, .acls],
            ownership: .preserve(strict: true)
        )
        #expect(options.strategy == .noClobber)
        #expect(!options.preservation.contains(.permissions))
        #expect(options.preservation.contains(.timestamps))
        #expect(options.preservation.contains(.extendedAttributes))
        #expect(options.preservation.contains(.acls))
        #expect(options.ownership == .preserve(strict: true))
    }

    @Test
    func `Strategy enum values`() {
        let replace = File.System.Write.Atomic.Strategy.replaceExisting
        let noClobber = File.System.Write.Atomic.Strategy.noClobber

        #expect(replace != noClobber)
        #expect(replace == .replaceExisting)
        #expect(noClobber == .noClobber)
    }

    @Test(.timeLimit(.minutes(1)))
    func `Async write and read back`() async throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "async.txt"
            let testData: [Byte] = ([10, 20, 30, 40, 50] as [UInt8]).map(Byte.init(bitPattern:))

            let bytes = testData
            try File.System.Write.Atomic.write(bytes.span, to: path)

            let readData = try File.System.Read.Full.read(from: path) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == testData)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Async write with options`() async throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "asyncopt.txt"

            let options = File.System.Write.Atomic.Options(strategy: .noClobber)
            let data: [Byte] = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))

            try File.System.Write.Atomic.write(data.span, to: path, options: options)

            let readData = try File.System.Read.Full.read(from: path) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == data)
        }
    }

    @Test
    func `parentVerificationFailed error description`() {
        let error = File.System.Write.Atomic.Error.parentVerificationFailed(
            path: "/nonexistent/parent",
            code: .posix(2),
            message: "No such file or directory"
        )
        #expect(error.description.contains("Parent directory"))
    }

    @Test
    func `tempFileCreationFailed error description`() {
        let error = File.System.Write.Atomic.Error.tempFileCreationFailed(
            directory: "/tmp",
            code: .posix(28),
            message: "No space left on device"
        )
        #expect(error.description.contains("temp file"))
        #expect(error.description.contains("No space left on device"))
    }

    @Test
    func `writeFailed error description`() {
        let error = File.System.Write.Atomic.Error.writeFailed(
            bytesWritten: 100,
            bytesExpected: 200,
            code: .posix(28),
            message: "No space left on device"
        )
        #expect(error.description.contains("Write failed"))
        #expect(error.description.contains("100"))
        #expect(error.description.contains("200"))
    }

    @Test
    func `syncFailed error description`() {
        let error = File.System.Write.Atomic.Error.syncFailed(code: .posix(5), message: "I/O error")
        #expect(error.description.contains("Sync failed"))
        #expect(error.description.contains("I/O error"))
    }

    @Test
    func `closeFailed error description`() {
        let error = File.System.Write.Atomic.Error.closeFailed(
            code: .posix(9),
            message: "Bad file descriptor"
        )
        #expect(error.description.contains("Close failed"))
        #expect(error.description.contains("Bad file descriptor"))
    }

    @Test
    func `metadataPreservationFailed error description`() {
        let error = File.System.Write.Atomic.Error.metadataPreservationFailed(
            operation: "chown",
            code: .posix(1),
            message: "Operation not permitted"
        )
        #expect(error.description.contains("Metadata preservation failed"))
        #expect(error.description.contains("chown"))
    }

    @Test
    func `destinationExists error description`() {
        let path: File.Path = "/tmp/existing.txt"
        let error = File.System.Write.Atomic.Error.destinationExists(path: path)
        #expect(error.description.contains("already exists"))
        #expect(error.description.contains(Swift.String(path)))
    }

    @Test
    func `renameFailed error description`() {
        let srcPath: File.Path = "/tmp/src"
        let dstPath: File.Path = "/tmp/dst"
        let error = File.System.Write.Atomic.Error.renameFailed(
            from: srcPath,
            to: dstPath,
            code: .posix(18),
            message: "Cross-device link"
        )
        #expect(error.description.contains("Rename failed"))
        #expect(error.description.contains(Swift.String(srcPath)))
        #expect(error.description.contains(Swift.String(dstPath)))
    }

    @Test
    func `directorySyncFailed error description`() {
        let path: File.Path = "/tmp"
        let error = File.System.Write.Atomic.Error.directorySyncFailed(
            path: path,
            code: .posix(5),
            message: "I/O error"
        )
        #expect(error.description.contains("Directory sync failed"))
        #expect(error.description.contains(Swift.String(path)))
    }
}

extension `File.System.Write.Atomic Tests`.Test.Integration {

    #if os(Linux) || os(macOS)
        @Test(.timeLimit(.minutes(1)))
        func `extendedAttributes preservation carries the replaced file's attributes`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "kept.txt"
                let empty: [Byte] = []
                try File.System.Write.Atomic.write(empty.span, to: path)
                let value = [Byte](utf8: "kept")
                try File.System.Metadata.Attributes.set("user.example.kept", to: value.span, at: path)

                let data: [Byte] = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(
                    data.span,
                    to: path,
                    options: .init(preservation: [.permissions, .extendedAttributes])
                )

                #expect(try File.System.Metadata.Attributes.get("user.example.kept", at: path) == value)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Without extendedAttributes preservation the replaced file's attributes are dropped`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "dropped.txt"
                let empty: [Byte] = []
                try File.System.Write.Atomic.write(empty.span, to: path)
                let value = [Byte](utf8: "dropped")
                try File.System.Metadata.Attributes.set("user.example.dropped", to: value.span, at: path)

                let data: [Byte] = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(data.span, to: path)

                #expect(try File.System.Metadata.Attributes.get("user.example.dropped", at: path) == nil)
            }
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `Racing noClobber writers never overwrite the destination`() async throws {
        let temporary = File.temporary(extension: "bin", prefix: "noclobber-race")
        try await temporary { path in
            let markers: [UInt8] = Array(1...16)
            let winners = await withTaskGroup(of: UInt8?.self) { group in
                for marker in markers {
                    group.addTask {
                        do {
                            try File.System.Write.Atomic.write(
                                [Byte(bitPattern: marker)],
                                to: path,
                                options: .init(strategy: .noClobber)
                            )
                            return marker
                        } catch {
                            return nil
                        }
                    }
                }
                var winners: [UInt8] = []
                for await winner in group {
                    if let winner { winners.append(winner) }
                }
                return winners
            }

            #expect(winners.count == 1)
            let readData = try File.System.Read.Full.read(from: path) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == winners.map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `createIntermediates creates directories with execute bit`() throws {
        try File.Directory.temporary { dir in
            let nested = dir.path / "subdir" / "file.txt"

            try File.System.Write.Atomic.write(([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)), to: nested, intermediates: .created)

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

            try File.System.Write.Atomic.write(([1] as [UInt8]).map(Byte.init(bitPattern:)), to: first, intermediates: .created)
            try File.System.Write.Atomic.write(([2] as [UInt8]).map(Byte.init(bitPattern:)), to: second, intermediates: .created)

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

            try File.System.Write.Atomic.write(([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)), to: nested, intermediates: .created)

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

            #expect(throws: File.System.Write.Atomic.Error.self) {
                try File.System.Write.Atomic.write(([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)), to: nested)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `createIntermediates preserves existing directories`() throws {
        try File.Directory.temporary { dir in
            let subdir = dir.path / "existing"
            try File.System.Create.Directory.create(at: subdir)
            let existingFile = subdir / "old.txt"
            try File.System.Write.Atomic.write(([1] as [UInt8]).map(Byte.init(bitPattern:)), to: existingFile)

            let newFile = subdir / "new.txt"
            try File.System.Write.Atomic.write(([2] as [UInt8]).map(Byte.init(bitPattern:)), to: newFile, intermediates: .created)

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
            let options = File.System.Write.Atomic.Options(strategy: .noClobber)

            try File.System.Write.Atomic.write(([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)), to: nested, intermediates: .created, options: options)

            let readData = try File.System.Read.Full.read(from: nested) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readData == ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `createIntermediates is independent of Options`() throws {
        try File.Directory.temporary { dir in

            let configurations: [(File.System.Write.Atomic.Options, File.Path.Component)] = try [
                (.init(strategy: .replaceExisting, durability: .full), File.Path.Component("replaceExisting-full")),
                (.init(strategy: .noClobber, durability: .dataOnly), File.Path.Component("noClobber-dataOnly")),
                (.init(strategy: .replaceExisting, durability: .none), File.Path.Component("replaceExisting-none")),
            ]

            for (options, name) in configurations {
                let nested = dir.path / name / "file.txt"
                try File.System.Write.Atomic.write(([1] as [UInt8]).map(Byte.init(bitPattern:)), to: nested, intermediates: .created, options: options)

                let readData = try File.System.Read.Full.read(from: nested) {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
                #expect(readData == ([1] as [UInt8]).map(Byte.init(bitPattern:)), "Failed for configuration: \(name)")
            }
        }
    }
}

#if os(Linux)
    extension `File.System.Write.Atomic Tests`.Test.Unit {

        @Test(.timeLimit(.minutes(1)))
        func `an atomic write writes to the path's own bytes`() throws {
            try File.Directory.temporary { directory in
                let name: [UInt8] = [0x66, 0xFF]
                let path = directory.path / File.Path.Component(unchecked: name.span)
                let bytes: [Byte] = [Byte(1)]

                try File.System.Write.Atomic.write(bytes, to: path)

                #expect(File.System.Stat.exists(at: path))
            }
        }
    }
#endif

extension `File.System.Write.Atomic Tests`.Test.`Edge Case` {
    @Test(.timeLimit(.minutes(1)), arguments: [230, 255])
    func `Write a file whose name fills the file system's limit`(length: Int) throws {
        try File.Directory.temporary { dir in
            let name = Swift.String(repeating: "é", count: length / 2) + Swift.String(repeating: "a", count: length % 2)
            let path = try File.Path(dir.path.string + "/" + name)
            let data: [Byte] = [Byte(bitPattern: 1)]

            try File.System.Write.Atomic.write(data, to: path)
            try File.System.Write.Atomic.write(data, to: path)

            #expect(try File.System.Read.Full.bytes(at: path) == data)
        }
    }
}

#if os(Linux) || os(macOS)
    extension `File.System.Write.Atomic Tests`.Test.Integration {
        @Test(.timeLimit(.minutes(1)))
        func `an atomic write over a link does not take the link's permissions`() async {
            await #expect(processExitsWith: .success) {
                _ = umask(0o022)
                try File.Directory.temporary { dir in
                    let target = dir.path / "target"
                    let link = dir.path / "link"
                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: target)
                    try File.System.Link.Symbolic.create(at: link, pointingTo: target)

                    try File.System.Write.Atomic.write([Byte(bitPattern: 66)], to: link)

                    #expect(try File.System.Metadata.Permissions(at: link).rawValue & 0o777 == 0o644)
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `an atomic write creates a file with the default permissions less the umask`() async {
            await #expect(processExitsWith: .success) {
                _ = umask(0o022)
                try File.Directory.temporary { dir in
                    let path = dir.path / "new"
                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: path)
                    #expect(try mode(at: path) == 0o644)

                    _ = umask(0o077)
                    let closed = dir.path / "closed"
                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: closed)
                    #expect(try mode(at: closed) == 0o600)
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `an atomic write creates a file with the permissions the caller states less the umask`() async {
            await #expect(processExitsWith: .success) {
                _ = umask(0o022)
                try File.Directory.temporary { dir in
                    let open = dir.path / "open"
                    try File.System.Write.Atomic.write(
                        [Byte(bitPattern: 65)],
                        to: open,
                        options: .init(permissions: [.owner.read, .owner.write, .group.read, .group.write])
                    )
                    #expect(try mode(at: open) == 0o640)

                    let readOnly = dir.path / "read-only"
                    try File.System.Write.Atomic.write(
                        [Byte(bitPattern: 65)],
                        to: readOnly,
                        options: .init(permissions: [.owner.read])
                    )
                    #expect(try mode(at: readOnly) == 0o400)
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a replaced file keeps its permissions only while they are preserved`() async {
            await #expect(processExitsWith: .success) {
                _ = umask(0o022)
                try File.Directory.temporary { dir in
                    let path = dir.path / "existing"
                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: path, options: .init(permissions: [.owner.read, .owner.write]))

                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: path)
                    #expect(try mode(at: path) == 0o600)

                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: path, options: .init(preservation: []))
                    #expect(try mode(at: path) == 0o644)
                }
            }
        }
    }
#endif

#if !os(Windows)
    extension `File.System.Write.Atomic Tests`.Test.Integration {
        @Test(.timeLimit(.minutes(1)))
        func `a directory in the way of an atomic write`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "taken"
                try File.System.Create.Directory.create(at: path)

                let error = #expect(throws: File.System.Write.Atomic.Error.self) {
                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: path)
                }
                guard case .renameFailed(_, _, let code, _) = error else {
                    Issue.record("\(String(describing: error))")
                    return
                }
                #expect(code == .EISDIR)
                #expect(error?.code == .EISDIR)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a file in the place of the parent`() throws {
            try File.Directory.temporary { dir in
                let file = dir.path / "file"
                try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: file)

                let atomic = #expect(throws: File.System.Write.Atomic.Error.self) {
                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: file / "under")
                }
                guard case .tempFileCreationFailed(_, let code, _) = atomic else {
                    Issue.record("\(String(describing: atomic))")
                    return
                }
                #expect(code == .ENOTDIR)

                let created = #expect(throws: File.System.Write.Atomic.Error.self) {
                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: file / "under", intermediates: .created)
                }
                guard case .parentVerificationFailed(_, let parentCode, _) = created else {
                    Issue.record("\(String(describing: created))")
                    return
                }
                #expect(parentCode == .ENOTDIR)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a parent that is missing`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "missing" / "file"

                let atomic = #expect(throws: File.System.Write.Atomic.Error.self) {
                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: path)
                }
                guard case .parentVerificationFailed(_, let code, _) = atomic else {
                    Issue.record("\(String(describing: atomic))")
                    return
                }
                #expect(code == .ENOENT)
            }
        }

        @Test(.enabled(if: geteuid() != 0), .timeLimit(.minutes(1)))
        func `a directory without write permission`() throws {
            try File.Directory.temporary { dir in
                let parent = dir.path / "closed"
                try File.System.Create.Directory.create(at: parent)
                try File.System.Metadata.Permissions.set([.owner.read, .owner.execute], at: parent)
                defer { try? File.System.Metadata.Permissions.set([.owner.all], at: parent) }
                let path = parent / "file"

                let atomic = #expect(throws: File.System.Write.Atomic.Error.self) {
                    try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: path)
                }
                guard case .tempFileCreationFailed(_, let code, _) = atomic else {
                    Issue.record("\(String(describing: atomic))")
                    return
                }
                #expect(code == .EACCES)

                let streaming = #expect(throws: File.System.Write.Streaming.Error.self) {
                    try File.System.Write.Streaming.write([Byte(bitPattern: 65)], to: path)
                }
                guard case .fileCreationFailed(_, let streamingCode, _) = streaming else {
                    Issue.record("\(String(describing: streaming))")
                    return
                }
                #expect(streamingCode == .EACCES)
            }
        }
    }
#endif

private func mode(at path: File.Path) throws -> UInt16 {
    try File.System.Metadata.Permissions(at: path).rawValue & 0o777
}

extension `File.System.Write.Atomic Tests`.Test.`Edge Case` {
    @Test(.timeLimit(.minutes(1))) func `a destination without a name cannot be written, nor a free one found for it`() {
        let bytes = [Byte(bitPattern: 65)]
        let errors = [
            #expect(throws: File.System.Write.Atomic.Error.self) { try File.System.Write.Atomic.write(bytes.span, to: "/" as File.Path) },
            #expect(throws: File.System.Write.Atomic.Error.self) { try File.System.Write.Atomic.free(bytes.span, to: "/") },
        ]
        for error in errors {
            guard case .tempFileCreationFailed(_, .invalid, _) = error else {
                Issue.record("\(String(describing: error))")
                continue
            }
        }
    }
}

#if !os(Windows)
    extension `File.System.Write.Atomic Tests`.Test.Integration {
        @Test(.timeLimit(.minutes(1)))
        func `a replaced file keeps its times and owner when asked`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                try File(path).write.atomic("old")
                let time = Time.Instant(secondsSinceUnixEpoch: 1_000_000_000)
                try Kernel.File.Times.set(access: time, modification: time, at: path.view)
                let before = try File.System.Stat.info(at: path)

                try File(path).write.atomic("new", options: .init(preservation: .timestamps, ownership: .preserve(strict: true)))
                let after = try File.System.Stat.info(at: path)
                #expect(after.times.modification == time)
                #expect(after.owner == before.owner)
                #expect(after.inode != before.inode)
                #expect(try File(path).read.bytes() == [Byte](utf8: "new"))
            }
        }

        @Test(
            .timeLimit(.minutes(1)),
            arguments: [
                (.extendedAttributes, [Byte(bitPattern: 7)]),
                ([.acls, .timestamps], nil),
                (.permissions, nil),
            ] as [(File.System.Write.Atomic.Preservation, [Byte]?)]
        )
        func `a replaced file keeps its attributes only when asked`(preservation: File.System.Write.Atomic.Preservation, expected: [Byte]?) throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                try File(path).write.atomic("old")
                try File.System.Metadata.Attributes.set("user.example", to: [Byte(bitPattern: 7)].span, at: path)
                try File(path).write.atomic("new", options: .init(preservation: preservation))
                #expect(try File.System.Metadata.Attributes.get("user.example", at: path) == expected)
            }
        }
    }
#endif

#if os(Linux) || os(macOS)
    extension `File.System.Write.Atomic Tests`.Test.`Edge Case` {
        @Test(.timeLimit(.minutes(1)))
        func `a bare name is written in the working directory, and not over what is there`() async {
            await #expect(processExitsWith: .success) {
                try File.Directory.temporary { dir in
                    try #require(unsafe chdir(dir.path.string) == 0)
                    let bytes = [Byte(bitPattern: 65)]
                    #expect(try File.System.Write.Atomic.free(bytes.span, to: "file") == "file")
                    #expect(throws: File.System.Write.Atomic.Error.destinationExists(path: "file")) {
                        _ = try File.System.Write.Atomic.write(bytes.span, to: "file" as File.Path, options: .init(strategy: .noClobber))
                    }
                    #expect(try File(dir.path / "file").read.bytes() == bytes)
                }
            }
        }
    }
#endif

#if os(Linux)
    extension `File.System.Write.Atomic Tests`.Test.Integration {
        @Test(.timeLimit(.minutes(1)), arguments: [true, false])
        func `a replaced file keeps its access list only when asked`(isAsked: Bool) throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                let name = "system.posix_acl_access"
                try File(path).write.atomic("old")
                let entries: [(UInt16, UInt16, UInt32)] = [(1, 6, .max), (2, 4, 1), (4, 4, .max), (16, 4, .max), (32, 4, .max)]
                var list: [UInt8] = [2, 0, 0, 0]
                for (tag, permissions, identity) in entries {
                    withUnsafeBytes(of: tag.littleEndian) { unsafe list.append(contentsOf: $0) }
                    withUnsafeBytes(of: permissions.littleEndian) { unsafe list.append(contentsOf: $0) }
                    withUnsafeBytes(of: identity.littleEndian) { unsafe list.append(contentsOf: $0) }
                }
                let access = list.map(Byte.init(bitPattern:))
                do throws(File.System.Metadata.Attributes.Error) {
                    try File.System.Metadata.Attributes.set(name, to: access.span, at: path)
                } catch  where error.code == .ENOTSUP {
                    return
                }
                try File(path).write.atomic("new", options: .init(preservation: isAsked ? .acls : .extendedAttributes))
                #expect(try File.System.Metadata.Attributes.get(name, at: path) == (isAsked ? access : nil))
            }
        }
    }
#endif
