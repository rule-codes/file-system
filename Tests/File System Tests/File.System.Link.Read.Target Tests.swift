import File_System_Test_Support
import Kernel
import Testing

@testable import File_System

enum `File.System.Link.Read.Target Tests` {}

extension `File.System.Link.Read.Target Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Link.Read.Target Tests`.Test.Unit {

    #if !os(Windows)

        @Test(.timeLimit(.minutes(1)))
        func `Read target of symlink to file`() throws {
            try File.Directory.temporary { dir in
                let targetPath = dir.path / "target.bin"
                let targetBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(targetBytes.span, to: targetPath)

                let linkPath = dir.path / "link"
                try File.System.Link.Symbolic.create(
                    at: linkPath,
                    pointingTo: targetPath
                )

                let target = try File.System.Link.Read.Target.target(of: linkPath)
                #expect(Swift.String(target) == Swift.String(targetPath))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Read target of symlink to directory`() throws {
            try File.Directory.temporary { dir in
                let targetPath = dir.path / "target-dir"
                try File.System.Create.Directory.create(at: targetPath)

                let linkPath = dir.path / "link"
                try File.System.Link.Symbolic.create(
                    at: linkPath,
                    pointingTo: targetPath
                )

                let target = try File.System.Link.Read.Target.target(of: linkPath)
                #expect(Swift.String(target) == Swift.String(targetPath))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Read target of dangling symlink`() throws {
            try File.Directory.temporary { dir in
                let targetPath = dir.path / "non-existent"
                let linkPath = dir.path / "link"

                try File.System.Link.Symbolic.create(
                    at: linkPath,
                    pointingTo: targetPath
                )

                let target = try File.System.Link.Read.Target.target(of: linkPath)
                #expect(Swift.String(target) == Swift.String(targetPath))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Read target of relative symlink`() throws {
            try File.Directory.temporary { dir in
                let targetPath = dir.path / "target.txt"
                try File.System.Write.Atomic.write([], to: targetPath)

                let linkPath = dir.path / "link.txt"
                try File.System.Link.Symbolic.create(
                    at: linkPath,
                    pointingTo: File.Path("target.txt")
                )

                let target = try File.System.Link.Read.Target.target(of: linkPath)
                #expect(Swift.String(target) == "target.txt")
            }
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `Read target of regular file throws error with isNotASymlink`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "file.bin"
            let fileBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(fileBytes.span, to: filePath)

            do throws(File.System.Link.Read.Target.Error) {
                _ = try File.System.Link.Read.Target.target(of: filePath)
                Issue.record("Expected error for regular file")
            } catch {
                #expect(error.isNotASymlink)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read target of directory throws error with isNotASymlink`() throws {
        try File.Directory.temporary { dir in
            let dirPath = dir.path / "subdir"
            try File.System.Create.Directory.create(at: dirPath)

            do throws(File.System.Link.Read.Target.Error) {
                _ = try File.System.Link.Read.Target.target(of: dirPath)
                Issue.record("Expected error for directory")
            } catch {
                #expect(error.isNotASymlink)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Read target of non-existent path throws error with isNotFound`() throws {
        try File.Directory.temporary { dir in
            let nonExistent = dir.path / "non-existent"

            do throws(File.System.Link.Read.Target.Error) {
                _ = try File.System.Link.Read.Target.target(of: nonExistent)
                Issue.record("Expected error for non-existent path")
            } catch {
                #expect(error.isNotFound)
            }
        }
    }

    @Test
    func `notASymlink error has correct description`() throws {
        let path = File.Path("/tmp/regular")
        let error = File.System.Link.Read.Target.Error.notASymlink(path)
        #expect(error.description.contains("Not a symbolic link"))
        #expect(error.isNotASymlink)
    }

    @Test
    func `isNotFound semantic accessor`() {
        let error = File.System.Link.Read.Target.Error.readlink(.notFound)
        #expect(error.isNotFound)
        #expect(!error.isNotASymlink)
    }

    @Test
    func `isPermissionDenied semantic accessor`() {
        let error = File.System.Link.Read.Target.Error.readlink(.permission)
        #expect(error.isPermissionDenied)
        #expect(!error.isNotFound)
    }

    @Test
    func `isNotASymlink semantic accessor`() {
        let error = File.System.Link.Read.Target.Error.notASymlink(File.Path("/tmp/file"))
        #expect(error.isNotASymlink)
        #expect(!error.isNotFound)
    }

}

#if !os(Windows)
    extension `File.System.Link.Read.Target Tests`.Test.Unit {
        @Test
        func `each cause answers only its own questions`() {
            typealias Failure = File.System.Link.Read.Target.Error
            let questions: [KeyPath<Failure, Bool>] = [\.isNotFound, \.isPermissionDenied, \.isNotASymlink]
            let answers: [(Failure, [KeyPath<Failure, Bool>])] = [
                (.stat(.platform(Error::Error(code: .ENOENT))), [\.isNotFound]),
                (.stat(.platform(Error::Error(code: .EACCES))), [\.isPermissionDenied]),
                (.stat(.platform(Error::Error(code: .EIO))), []),
                (.readlink(.notFound), [\.isNotFound]),
                (.readlink(.permission), [\.isPermissionDenied]),
                (.readlink(.notSymbolicLink), [\.isNotASymlink]),
                (.notASymlink("/file"), [\.isNotASymlink]),
            ]
            for (error, expected) in answers {
                #expect(questions.filter { error[keyPath: $0] } == expected, "\(error)")
            }
        }

        @Test
        func `each description names the step and its cause`() {
            let cause = Error::Error(code: .EIO)
            #expect("\(File.System.Link.Read.Target.Error.stat(.platform(cause)))" == "Stat failed: \(cause)")
            #expect("\(File.System.Link.Read.Target.Error.readlink(.platform(cause)))" == "Readlink failed: \(cause)")
        }
    }
#endif
