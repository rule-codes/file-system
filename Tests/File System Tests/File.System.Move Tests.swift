import File_System_Test_Support
import Kernel
import Kernel_File
import Testing

@testable import File_System

enum `File.System.Move Tests` {}

extension `File.System.Move Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Move Tests`.Test.Unit {

    @Test(.timeLimit(.minutes(1)))
    func `Move file to new location`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "source.bin"
            let destPath = dir.path / "dest.bin"

            let sourceBytes = ([10, 20, 30, 40] as [UInt8]).map(Byte.init(bitPattern:))

            try File.System.Write.Atomic.write(sourceBytes.span, to: sourcePath)

            let originalData = try File.System.Read.Full.read(from: sourcePath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }

            try File.System.Move.move(from: sourcePath, to: destPath)

            #expect(File.System.Stat.exists(at: destPath))

            let destData = try File.System.Read.Full.read(from: destPath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(originalData == destData)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Move removes source file`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "source.bin"
            let destPath = dir.path / "dest.bin"

            let sourceBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))

            try File.System.Write.Atomic.write(sourceBytes.span, to: sourcePath)

            try File.System.Move.move(from: sourcePath, to: destPath)

            #expect(!File.System.Stat.exists(at: sourcePath))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Move empty file`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "source.bin"
            let destPath = dir.path / "dest.bin"

            try File.System.Write.Atomic.write([Byte]().span, to: sourcePath)

            try File.System.Move.move(from: sourcePath, to: destPath)

            try File.System.Read.Full.read(from: destPath) { span in
                #expect(span.count == 0)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Rename file in same directory`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "source.bin"
            let destPath = dir.path / "renamed.bin"

            let sourceBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))

            try File.System.Write.Atomic.write(sourceBytes.span, to: sourcePath)

            try File.System.Move.move(from: sourcePath, to: destPath)

            #expect(!File.System.Stat.exists(at: sourcePath))
            #expect(File.System.Stat.exists(at: destPath))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Move with overwrite option`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "source.bin"
            let destPath = dir.path / "dest.bin"

            let sourceBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))

            try File.System.Write.Atomic.write(sourceBytes.span, to: sourcePath)
            let destBytes = ([99, 99] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(destBytes.span, to: destPath)

            let options = File.System.Move.Options(overwrite: true)
            try File.System.Move.move(from: sourcePath, to: destPath, options: options)

            let destData = try File.System.Read.Full.read(from: destPath) {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(destData == ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Move without overwrite throws when destination exists`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "source.bin"
            let destPath = dir.path / "dest.bin"

            let sourceBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))

            try File.System.Write.Atomic.write(sourceBytes.span, to: sourcePath)
            let destBytes = ([99, 99] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(destBytes.span, to: destPath)

            let options = File.System.Move.Options(overwrite: false)
            #expect(throws: File.System.Move.Error.self) {
                try File.System.Move.move(from: sourcePath, to: destPath, options: options)
            }
        }
    }

    @Test
    func `Options default values`() {
        let options = File.System.Move.Options()
        #expect(options.overwrite == false)
    }

    @Test
    func `Options custom values`() {
        let options = File.System.Move.Options(overwrite: true)
        #expect(options.overwrite == true)
    }

    @Test(.timeLimit(.minutes(1)))
    func `Move non-existent source throws sourceNotFound`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "non-existent.bin"
            let destPath = dir.path / "dest.bin"

            #expect(throws: File.System.Move.Error.self) {
                try File.System.Move.move(from: sourcePath, to: destPath)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Move to existing file without overwrite throws error with isDestinationExists`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "source.bin"
            let destPath = dir.path / "dest.bin"

            let sourceBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))

            try File.System.Write.Atomic.write(sourceBytes.span, to: sourcePath)
            let destBytes = ([99] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(destBytes.span, to: destPath)

            do throws(File.System.Move.Error) {
                try File.System.Move.move(from: sourcePath, to: destPath)
                Issue.record("Expected error for existing destination")
            } catch {
                #expect(error.isDestinationExists)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `isSourceNotFound semantic accessor`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "non-existent.bin"
            let destPath = dir.path / "dest.bin"

            do throws(File.System.Move.Error) {
                try File.System.Move.move(from: sourcePath, to: destPath)
                Issue.record("Expected error for non-existent source")
            } catch {
                #expect(error.isSourceNotFound)
                #expect(!error.isDestinationExists)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `isDestinationExists semantic accessor`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "source.bin"
            let destPath = dir.path / "dest.bin"

            let sourceBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))

            try File.System.Write.Atomic.write(sourceBytes.span, to: sourcePath)
            let destBytes = ([99] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(destBytes.span, to: destPath)

            do throws(File.System.Move.Error) {
                try File.System.Move.move(from: sourcePath, to: destPath)
                Issue.record("Expected error for existing destination")
            } catch {
                #expect(error.isDestinationExists)
                #expect(!error.isSourceNotFound)
            }
        }
    }

    @Test
    func `destinationExists error contains path in description`() throws {
        let path = File.Path("/tmp/existing")
        let error = File.System.Move.Error.destinationExists(path)
        #expect(error.description.contains("already exists"))
    }

    @Test
    func `rename error wraps Kernel.Rename.Error`() {
        let error = File.System.Move.Error.rename(.notFound)
        #expect(error.isSourceNotFound)
        #expect(error.description.contains("Rename failed"))
    }

    @Test
    func `isPermissionDenied semantic accessor`() {
        let error = File.System.Move.Error.rename(.permission)
        #expect(error.isPermissionDenied)
        #expect(!error.isSourceNotFound)
    }
}

#if !os(Windows)
    extension `File.System.Move Tests`.Test.`Edge Case` {

        @Test(.timeLimit(.minutes(1)))
        func `Move without overwrite refuses a destination its stat cannot see`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source.bin"
                let destPath = dir.path / "dest.bin"
                let missingPath = dir.path / "missing.bin"

                let sourceBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(sourceBytes.span, to: sourcePath)
                try File.System.Link.Symbolic.create(at: destPath, pointingTo: missingPath)

                let options = File.System.Move.Options(overwrite: false)
                var refused = false
                do throws(File.System.Move.Error) {
                    try File.System.Move.move(from: sourcePath, to: destPath, options: options)
                } catch {
                    refused = error.isDestinationExists
                }

                #expect(refused)
                #expect(File.System.Stat.exists(at: sourcePath))
                let destInfo = try File.System.Stat.info(at: destPath, links: .unfollowed)
                #expect(destInfo.type == .symbolicLink)
            }
        }
    }
#endif

extension `File.System.Move Tests`.Test.Integration {

    @Test(.timeLimit(.minutes(1)))
    func `Cross-volume fallback moves a directory with its contents`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "source"
            let destPath = dir.path / "dest"
            try File.System.Create.Directory.create(at: sourcePath / "nested", intermediates: .created)
            let fileBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(fileBytes.span, to: sourcePath / "nested" / "file.bin")

            try File.System.Move.copyAndDelete(from: sourcePath, to: destPath, options: .init())

            #expect(!File.System.Stat.exists(at: sourcePath))
            let movedData = try File.System.Read.Full.read(from: destPath / "nested" / "file.bin") {
                $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
            }
            #expect(movedData == fileBytes)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Cross-volume fallback refuses an existing directory destination without overwrite`() throws {
        try File.Directory.temporary { dir in
            let sourcePath = dir.path / "source"
            let destPath = dir.path / "dest"
            try File.System.Create.Directory.create(at: sourcePath)
            try File.System.Create.Directory.create(at: destPath)

            #expect(throws: File.System.Move.Error.self) {
                try File.System.Move.copyAndDelete(from: sourcePath, to: destPath, options: .init())
            }
            #expect(File.System.Stat.exists(at: sourcePath))
        }
    }
}

#if !os(Windows)
    extension `File.System.Move Tests`.Test.Unit {
        @Test
        func `each cause answers only its own questions`() {
            typealias Failure = File.System.Move.Error
            let questions: [KeyPath<Failure, Bool>] = [\.isSourceNotFound, \.isDestinationExists, \.isPermissionDenied]
            let answers: [(Failure, [KeyPath<Failure, Bool>])] = [
                (.destinationExists("/file"), [\.isDestinationExists]),
                (.rename(.notFound), [\.isSourceNotFound]),
                (.rename(.permission), [\.isPermissionDenied]),
                (.copy(.sourceNotFound), [\.isSourceNotFound]),
                (.copy(.destinationExists), [\.isDestinationExists]),
                (.copy(.permissionDenied), [\.isPermissionDenied]),
                (.copy(.isDirectory), []),
                (.cleanup(.permission), [\.isPermissionDenied]),
                (.cleanup(.notFound), []),
            ]
            for (error, expected) in answers {
                #expect(questions.filter { error[keyPath: $0] } == expected, "\(error)")
            }
        }

        @Test
        func `each description names the step and its cause`() {
            #expect("\(File.System.Move.Error.copy(.isDirectory))" == "Copy failed (cross-device): \(File.System.Copy.Error.isDirectory)")
            #expect("\(File.System.Move.Error.cleanup(.busy))" == "Source cleanup failed after copy: \(Kernel.File.Delete.Error.busy)")
        }
    }
#endif
