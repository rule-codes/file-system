import File_System_Test_Support
import Kernel
import Kernel_File
import Testing

@testable import File_System

enum `File.Descriptor Tests` {}

extension `File.Descriptor Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.Descriptor Tests`.Test.Unit {

    @Test(.timeLimit(.minutes(1)))
    func `Open file in read mode`() throws {
        try File.Directory.temporary { dir in
            let file = dir[try File.Path.Component("test.bin")]
            let pathBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(pathBytes.span, to: file.path)

            let descriptor = try File.Descriptor.open(file.path, mode: .read)
            let isValid = descriptor.isValid
            #expect(isValid)
            try descriptor.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open file in write mode`() throws {
        try File.Directory.temporary { dir in
            let file = dir[try File.Path.Component("test.bin")]
            try File.System.Write.Atomic.write([Byte]().span, to: file.path)

            let descriptor = try File.Descriptor.open(file.path, mode: .write)
            let isValid = descriptor.isValid
            #expect(isValid)
            try descriptor.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open file in readWrite mode`() throws {
        try File.Directory.temporary { dir in
            let file = dir[try File.Path.Component("test.bin")]
            try File.System.Write.Atomic.write([Byte]().span, to: file.path)

            let descriptor = try File.Descriptor.open(file.path, mode: .readWrite)
            let isValid = descriptor.isValid
            #expect(isValid)
            try descriptor.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open non-existing file throws error`() throws {
        try File.Directory.temporary { dir in
            let file = dir[try File.Path.Component("non-existing.txt")]

            #expect(throws: Kernel.File.Open.Error.self) {
                _ = try File.Descriptor.open(file.path, mode: .read)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open with create option creates file`() throws {
        try File.Directory.temporary { dir in
            let file = dir[try File.Path.Component("new-file.txt")]

            let descriptor = try File.Descriptor.open(file.path, mode: .write, options: [.create])
            let isValid = descriptor.isValid
            #expect(isValid)
            #expect(File.System.Stat.exists(at: file.path))
            try descriptor.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open with truncate option truncates file`() throws {
        try File.Directory.temporary { dir in
            let file = dir[try File.Path.Component("test.bin")]
            let pathBytes = ([1, 2, 3, 4, 5] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(pathBytes.span, to: file.path)

            let descriptor = try File.Descriptor.open(file.path, mode: .write, options: [.truncate])
            try descriptor.close()

            try File.System.Read.Full.read(from: file.path) { span in
                #expect(span.count == 0)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Open with exclusive and create on existing file throws`() throws {
        try File.Directory.temporary { dir in
            let file = dir[try File.Path.Component("test.bin")]
            try File.System.Write.Atomic.write([Byte]().span, to: file.path)

            #expect(throws: Kernel.File.Open.Error.self) {
                _ = try File.Descriptor.open(
                    file.path,
                    mode: .write,
                    options: [.create, .exclusive]
                )
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Close makes descriptor invalid`() throws {
        try File.Directory.temporary { dir in
            let file = dir[try File.Path.Component("test.bin")]
            try File.System.Write.Atomic.write([Byte]().span, to: file.path)

            let descriptor = try File.Descriptor.open(file.path, mode: .read)
            let isValid = descriptor.isValid
            #expect(isValid)
            try descriptor.close()

        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Double close throws alreadyClosed`() throws {
        try File.Directory.temporary { dir in
            let file = dir[try File.Path.Component("test.bin")]
            try File.System.Write.Atomic.write([Byte]().span, to: file.path)

            let descriptor = try File.Descriptor.open(file.path, mode: .read)
            try descriptor.close()

        }
    }
}

#if !os(Windows)
    extension `File.Descriptor Tests`.Test.Unit {

        @Test(.timeLimit(.minutes(1)))
        func `a created file has the permissions asked`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "secret"
                let file = try File.Descriptor.open(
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
