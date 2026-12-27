import File_System_Test_Support
import Kernel
import Kernel_File
import Testing

@testable import File_System

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#endif

enum `File.Handle Tests` {}

extension `File.Handle Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.Handle Tests`.Test.Unit {

    @Test(.timeLimit(.minutes(1)))
    func `Open file for reading`() throws {
        try File.Directory.temporary { dir in
            let content: [Byte] = ([1, 2, 3, 4, 5] as [UInt8]).map(Byte.init(bitPattern:))
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            let handle = try File.Handle.open(filePath, mode: .read)
            let isValid = handle.isValid
            let mode = handle.mode
            #expect(isValid)
            #expect(mode == .read)
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open file for writing`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write([Byte]().span, to: filePath)

            let handle = try File.Handle.open(filePath, mode: .write)
            let isValid = handle.isValid
            let mode = handle.mode
            #expect(isValid)
            #expect(mode == .write)
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open file for read/write`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write([Byte]().span, to: filePath)

            let handle = try File.Handle.open(filePath, mode: .readWrite)
            let isValid = handle.isValid
            let mode = handle.mode
            #expect(isValid)
            #expect(mode == .readWrite)
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open file for append`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write([Byte]().span, to: filePath)

            let handle = try File.Handle.open(filePath, mode: .write, options: [.append])
            let isValid = handle.isValid
            let mode = handle.mode
            #expect(isValid)
            #expect(mode == .write)
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open with create option`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"

            let handle = try File.Handle.open(filePath, mode: .write, options: [.create])
            let isValid = handle.isValid
            #expect(isValid)
            #expect(File.System.Stat.exists(at: filePath))
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open non-existing file throws error`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "non-existing.txt"

            #expect(throws: Kernel.File.Open.Error.self) {
                _ = try File.Handle.open(filePath, mode: .read)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read bytes from file`() throws {
        try File.Directory.temporary { dir in
            let content: [Byte] = ([10, 20, 30, 40, 50] as [UInt8]).map(Byte.init(bitPattern:))
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            var handle = try File.Handle.open(filePath, mode: .read)
            let readData = try handle.read(count: 5)
            #expect(readData == content)
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read partial bytes`() throws {
        try File.Directory.temporary { dir in
            let content: [Byte] = ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10] as [UInt8]).map(Byte.init(bitPattern:))
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            var handle = try File.Handle.open(filePath, mode: .read)

            let firstPart = try handle.read(count: 5)
            #expect(firstPart == ([1, 2, 3, 4, 5] as [UInt8]).map(Byte.init(bitPattern:)))

            let secondPart = try handle.read(count: 5)
            #expect(secondPart == ([6, 7, 8, 9, 10] as [UInt8]).map(Byte.init(bitPattern:)))
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read at EOF returns empty`() throws {
        try File.Directory.temporary { dir in
            let content: [Byte] = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            var handle = try File.Handle.open(filePath, mode: .read)

            _ = try handle.read(count: 3)
            let atEOF = try handle.read(count: 10)
            #expect(atEOF.isEmpty)
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read more than available returns available`() throws {
        try File.Directory.temporary { dir in
            let content: [Byte] = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            var handle = try File.Handle.open(filePath, mode: .read)

            let readData = try handle.read(count: 100)
            #expect(readData == content)
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Write bytes to file`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write([Byte]().span, to: filePath)

            var handle = try File.Handle.open(filePath, mode: .write, options: [.truncate])

            let data: [Byte] = ([100, 101, 102, 103, 104] as [UInt8]).map(Byte.init(bitPattern:))
            try handle.write(data.span)
            try handle.close()

            let readBack = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readBack == data)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Write empty data`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.bin"
            let fileBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(fileBytes.span, to: filePath)

            var handle = try File.Handle.open(filePath, mode: .write, options: [.truncate])

            let data: [Byte] = []
            try handle.write(data.span)
            try handle.close()

            let readBack = try File.System.Read.Full.read(from: filePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(readBack.isEmpty)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Seek from start`() throws {
        try File.Directory.temporary { dir in
            let content: [Byte] = ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10] as [UInt8]).map(Byte.init(bitPattern:))
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            var handle = try File.Handle.open(filePath, mode: .read)

            let newPos = try handle.seek(to: 5, from: .start)
            #expect(newPos == 5)

            let readData = try handle.read(count: 3)
            #expect(readData == ([6, 7, 8] as [UInt8]).map(Byte.init(bitPattern:)))
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Seek from current`() throws {
        try File.Directory.temporary { dir in
            let content: [Byte] = ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10] as [UInt8]).map(Byte.init(bitPattern:))
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            var handle = try File.Handle.open(filePath, mode: .read)

            _ = try handle.read(count: 3)
            let newPos = try handle.seek(to: 2, from: .current)
            #expect(newPos == 5)

            let readData = try handle.read(count: .one)
            #expect(readData == ([6] as [UInt8]).map(Byte.init(bitPattern:)))
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Seek from end`() throws {
        try File.Directory.temporary { dir in
            let content: [Byte] = ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10] as [UInt8]).map(Byte.init(bitPattern:))
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            var handle = try File.Handle.open(filePath, mode: .read)

            let newPos = try handle.seek(to: -3, from: .end)
            #expect(newPos == 7)

            let readData = try handle.read(count: 3)
            #expect(readData == ([8, 9, 10] as [UInt8]).map(Byte.init(bitPattern:)))
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Get current position`() throws {
        try File.Directory.temporary { dir in
            let content: [Byte] = ([1, 2, 3, 4, 5] as [UInt8]).map(Byte.init(bitPattern:))
            let filePath = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: filePath)

            var handle = try File.Handle.open(filePath, mode: .read)

            let pos1 = try handle.seek(to: 0, from: .current)
            #expect(pos1 == 0)
            _ = try handle.read(count: 3)
            let pos2 = try handle.seek(to: 0, from: .current)
            #expect(pos2 == 3)
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Sync flushes to disk`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            var handle = try File.Handle.open(filePath, mode: .write, options: [.create])

            let data: [Byte] = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            try handle.write(data.span)
            try handle.sync()
            try handle.close()

            #expect(File.System.Stat.exists(at: filePath))
        }
    }
}

extension `File.Handle Tests`.Test.`Edge Case` {
    @Test(.timeLimit(.minutes(1)))
    func `advance refuses more bytes than there were, and a sum that does not fit`() {
        #expect(throws: File.Handle.Error.shortWrite(written: 3, expected: 10)) {
            try File.Handle.advance(totalWritten: 3, by: 8, expected: 10)
        }
        #expect(throws: File.Handle.Error.shortWrite(written: 3, expected: .max)) {
            try File.Handle.advance(totalWritten: 3, by: .max, expected: .max)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a read of the largest count gives what the file holds, and a read of none gives none`() throws {
        try File.Directory.temporary { dir in
            let content = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            let path = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: path)
            var handle = try File.Handle.open(path, mode: .read)
            #expect(try handle.read(count: 0) == [])
            #expect(try handle.read(count: Cardinal(UInt.max)) == content)
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a write through a handle opened for reading fails as a write, not a short write`() throws {
        try File.Directory.temporary { dir in
            let content = [Byte(bitPattern: 1)]
            let path = dir.path / "test.bin"
            try File.System.Write.Atomic.write(content.span, to: path)
            var handle = try File.Handle.open(path, mode: .read)
            do throws(File.Handle.Error) {
                try handle.write(content.span)
                Issue.record("the write did not fail")
            } catch {
                guard case .write(let cause) = error else {
                    Issue.record("\(error)")
                    return
                }
                #expect(!error.isShortWrite)
                #expect(error.description == "Write failed: \(cause)")
            }
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `advance throws shortWrite when a syscall reports zero progress`() {
        #expect(throws: File.Handle.Error.self) {
            _ = try File.Handle.advance(totalWritten: 3, by: 0, expected: 10)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `advance shortWrite carries the written and expected byte counts`() {
        do throws(File.Handle.Error) {
            _ = try File.Handle.advance(totalWritten: 3, by: 0, expected: 10)
            Issue.record("Expected .shortWrite to be thrown")
        } catch {
            guard case .shortWrite(let written, let expected) = error else {
                Issue.record("Expected .shortWrite, got \(error)")
                return
            }
            #expect(written == 3)
            #expect(expected == 10)
            #expect(error.isShortWrite)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `advance accumulates progress when a syscall reports bytes written`() throws {
        let total = try File.Handle.advance(totalWritten: 3, by: 4, expected: 10)
        #expect(total == 7)
    }
}

#if !os(Windows)
    extension `File.Handle Tests`.Test.Unit {

        @Test(.timeLimit(.minutes(1)))
        func `a created file has the permissions asked`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "secret"
                let file = try File.Handle.open(
                    path,
                    mode: .write,
                    permissions: Kernel.File.Permissions(rawValue: 0o600),
                    options: [.create, .exclusive, .execClose]
                )
                try file.close()
                #expect(try Kernel.File.Stats.get(path: path.view).permissions.rawValue & 0o777 == 0o600)
            }
        }
    }
#endif
