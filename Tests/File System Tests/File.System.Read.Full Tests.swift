import Either
import File_System_Test_Support
import Kernel
import Standard_Library_Extensions_Test_Support
import Testing

@testable import File_System

extension `File.System.Read.Full Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Read.Full Tests`.Test.Unit {

    @Test(.timeLimit(.minutes(1)))
    func `Read small file`() throws {
        let content: [Byte] = ([72, 101, 108, 108, 111] as [UInt8]).map(Byte.init(bitPattern:))
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            let readContent = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readContent == content)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read empty file`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "empty.bin"
            try File.System.Write.Atomic.write([Byte]().span, to: filePath)

            let readContent = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readContent.isEmpty)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read file with text content`() throws {
        let text = "Hello, World!"
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            let bytes: [Byte] = Array(text.utf8).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(bytes, to: filePath)

            let readString = try File.System.Read.Full.read(from: filePath) { span in
                span.withUnsafeBytes { buffer in
                    unsafe Swift.String(decoding: [UInt8](buffer), as: UTF8.self)
                }
            }
            #expect(readString == text)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read binary data`() throws {

        let content: [Byte] = ([0x00, 0x01, 0xFF, 0xFE, 0x7F, 0x80] as [UInt8]).map(Byte.init(bitPattern:))
        try File.Directory.temporary { dir in
            let filePath = dir.path / "binary.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            let readContent = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readContent == content)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read larger file`() throws {

        let content = [Byte](repeating: Byte(bitPattern: 0xAB), count: 64 * 1024)
        try File.Directory.temporary { dir in
            let filePath = dir.path / "large.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            let readContent = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readContent.count == 64 * 1024)
            #expect(readContent == content)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read file with various byte values`() throws {

        let content = (0...255).map { Byte(UInt8($0)) }
        try File.Directory.temporary { dir in
            let filePath = dir.path / "bytes.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            let readContent = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readContent == content)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read non-existing file throws pathNotFound`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "non-existing.txt"

            #expect(throws: Either<File.System.Read.Full.Error, Never>.self) {
                try File.System.Read.Full.read(from: filePath) {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read directory throws isDirectory`() throws {
        try File.Directory.temporary { dir in
            #expect(throws: Either<File.System.Read.Full.Error, Never>.self) {
                try File.System.Read.Full.read(from: dir.path) {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read directory reports isDirectory, not an open failure`() throws {
        try File.Directory.temporary { dir in
            do throws(File.System.Read.Full.Error) {
                _ = try File.System.Read.Full.bytes(at: dir.path)
                Issue.record("reading a directory succeeded")
            } catch {
                #expect(error.isDirectory)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Async read file`() async throws {
        let content: [Byte] = ([1, 2, 3, 4, 5] as [UInt8]).map(Byte.init(bitPattern:))
        try File.Directory.temporary { dir in
            let filePath = dir.path / "async.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            let readContent = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readContent == content)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Async read empty file`() async throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "async-empty.bin"
            try File.System.Write.Atomic.write([Byte]().span, to: filePath)

            let readContent = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readContent.isEmpty)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Throwing-body read returning nil preserves the Optional injection`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "throwing-body-nil.bin"
            let payload = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(payload.span, to: filePath)

            let result: Int? = try File.System.Read.Full.read(from: filePath) {
                (_: Swift.Span<Byte>) throws(Never) -> Int? in
                nil
            }
            #expect(result == nil)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Throwing-body read where body throws surfaces as Either right`() throws {
        struct BodyError: Swift.Error, Equatable {}

        try File.Directory.temporary { dir in
            let filePath = dir.path / "throwing-body-throws.bin"
            let payload = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(payload.span, to: filePath)

            do {
                let _: Int = try File.System.Read.Full.read(from: filePath) {
                    (_: Swift.Span<Byte>) throws(BodyError) -> Int in
                    throw BodyError()
                }
                Issue.record("Expected the read call to throw")
            } catch let error as Either<File.System.Read.Full.Error, BodyError> {
                guard case .right(let bodyError) = error else {
                    Issue.record("Expected .right(BodyError), got \(error)")
                    return
                }
                #expect(bodyError == BodyError())
            } catch {
                Issue.record(
                    "Expected Either<Read.Full.Error, BodyError>, got \(type(of: error)): \(error)"
                )
            }
        }
    }

    @Test
    func `isNotFound semantic accessor`() {
        let error = File.System.Read.Full.Error.open(.path(.notFound))
        #expect(error.isNotFound)
        #expect(!error.isPermissionDenied)
    }

    #if !os(Windows)
        @Test
        func `isPermissionDenied semantic accessor`() {
            let error = File.System.Read.Full.Error.open(
                .platform(Error::Error(code: .EACCES))
            )
            #expect(error.isPermissionDenied)
            #expect(!error.isNotFound)
        }
    #endif

    #if os(Windows)
        @Test
        func `isPermissionDenied semantic accessor maps Win32 ERROR_ACCESS_DENIED`() {
            let error = File.System.Read.Full.Error.open(
                .platform(Error::Error(code: .ERROR_ACCESS_DENIED))
            )
            #expect(error.isPermissionDenied)
            #expect(!error.isNotFound)
        }
    #endif

    @Test
    func `isDirectory semantic accessor`() {
        let path: File.Path = "/tmp"
        let error = File.System.Read.Full.Error.isDirectory(path)
        #expect(error.isDirectory)
        #expect(!error.isNotFound)
        #expect(error.description.contains("Is a directory"))
    }

    @Test
    func `isTooManyOpenFiles semantic accessor`() {
        let error = File.System.Read.Full.Error.open(.handle(.limit(.process)))
        #expect(error.isTooManyOpenFiles)
        #expect(!error.isNotFound)
    }

    @Test
    func `Error description contains failure message`() {
        let error = File.System.Read.Full.Error.open(.path(.notFound))
        #expect(error.description.contains("Open failed"))
    }
}

#if !os(Windows)

    extension `File.System.Read.Full Tests`.Test.`Edge Case` {

        @Test(.timeLimit(.minutes(1)))
        func `a read of a missing file carries ENOENT`() throws {
            try File.Directory.temporary { dir in
                let error = #expect(throws: File.System.Read.Full.Error.self) {
                    try File.System.Read.Full.bytes(at: dir.path / "missing")
                }
                #expect(error?.code == .ENOENT)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a read of a directory carries EISDIR`() throws {
            try File.Directory.temporary { dir in
                let error = #expect(throws: File.System.Read.Full.Error.self) {
                    try File.System.Read.Full.bytes(at: dir.path)
                }
                #expect(error?.code == .EISDIR)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a read below a file carries ENOTDIR`() throws {
            try File.Directory.temporary { dir in
                try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: dir.path / "file")
                let error = #expect(throws: File.System.Read.Full.Error.self) {
                    try File.System.Read.Full.bytes(at: dir.path / "file" / "below")
                }
                #expect(error?.code == .ENOTDIR)
            }
        }
    }

#endif

#if !os(Windows)
    extension `File.System.Read.Full Tests`.Test.Unit {
        @Test func `each question about a read error is answered yes by its own cause alone`() {
            let platform = { (code: Error::Error.Code) in Error::Error(code: code) }
            let errors: [File.System.Read.Full.Error] = [
                .open(.path(.notFound)), .open(.platform(platform(.EACCES))), .open(.path(.isDirectory)), .isDirectory("/a"),
                .open(.handle(.limit(.process))), .stat(.platform(platform(.EIO))), .read(.platform(platform(.EIO))),
            ]
            #expect(errors.map(\.isNotFound) == [true, false, false, false, false, false, false])
            #expect(errors.map(\.isPermissionDenied) == [false, true, false, false, false, false, false])
            #expect(errors.map(\.isDirectory) == [false, false, true, true, false, false, false])
            #expect(errors.map(\.isTooManyOpenFiles) == [false, false, false, false, true, false, false])
        }

        @Test func `a read error gives the code of its cause, and says which step failed`() {
            let cause = Error::Error(code: .EIO)
            #expect(File.System.Read.Full.Error.stat(.platform(cause)).code == .EIO)
            #expect(File.System.Read.Full.Error.stat(.handle(.invalid)).code == .EBADF)
            #expect(File.System.Read.Full.Error.read(.platform(cause)).code == .EIO)
            #expect(File.System.Read.Full.Error.stat(.platform(cause)).description == "Stat failed: \(cause)")
            #expect(File.System.Read.Full.Error.read(.platform(cause)).description == "Read failed: \(cause)")
            #expect(File.System.Read.Full.Error.isDirectory("/a/directory").description == "Is a directory: /a/directory")
        }

        @Test(.timeLimit(.minutes(1))) func `a link that leads to itself is reported as a loop, not a directory`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "loop"
                try File.System.Link.Symbolic.create(at: path, pointingTo: path)
                let error = #expect(throws: File.System.Read.Full.Error.self) { try File(path).read.bytes() }
                #expect(error?.code == .ELOOP)
                #expect(error?.isDirectory == false)
            }
        }
    }
#endif

#if os(Linux)
    extension `File.System.Read.Full Tests`.Test.`Edge Case` {

        @Test(.hang)
        func `a file that states no size is read to its end`() throws {
            let content = try File.System.Read.Full.bytes(at: "/proc/self/status")
            #expect(Swift.String(decoding: content.map { UInt8(bitPattern: $0) }, as: UTF8.self).contains("Name:"))
        }

        @Test(.hang, arguments: [0, 1, 4_095, 9_999, 10_000, 10_001, 20_000])
        func `a stated size that is no longer right is only a first guess`(size: Int) throws {
            let content = (0..<10_000).map { Byte(UInt8(truncatingIfNeeded: $0)) }
            try File.Directory.temporary { dir in
                let path = dir.path / "changed.bin"
                try File.System.Write.Atomic.write(content.span, to: path)
                let descriptor = try Kernel.File.Open.open(
                    path: path.view,
                    mode: .read,
                    permissions: Kernel.File.Permissions(rawValue: 0),
                    options: [.execClose]
                )
                #expect(try File.System.Read.contents(of: descriptor, expecting: size) == content)
            }
        }
    }
#endif
