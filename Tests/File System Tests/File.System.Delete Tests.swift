import File_System_Test_Support
import Kernel
import Standard_Library_Extensions_Test_Support
import Testing

@testable import File_System

enum `File.System.Delete Tests` {}

extension `File.System.Delete Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Delete Tests`.Test.Unit {

    @Test(.timeLimit(.minutes(1)))
    func `Delete existing file`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            try File.System.Write.Atomic.write([Byte](utf8: "test"), to: filePath)

            try File.System.Delete.delete(at: filePath)

            #expect(!File.System.Stat.exists(at: filePath))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Delete non-existing file throws pathNotFound`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "non-existing.txt"

            #expect(throws: File.System.Delete.Error.self) {
                try File.System.Delete.delete(at: filePath)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Delete empty directory`() throws {
        try File.Directory.temporary { dir in
            let subdir = dir.path / "subdir"
            try File.System.Create.Directory.create(at: subdir)

            try File.System.Delete.delete(at: subdir)

            #expect(!File.System.Stat.exists(at: subdir))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Delete non-empty directory without recursive throws`() throws {
        try File.Directory.temporary { dir in
            let subdir = dir.path / "subdir"
            try File.System.Create.Directory.create(at: subdir)
            try File.System.Write.Atomic.write([Byte](utf8: "content"), to: subdir / "file.txt")

            #expect(throws: File.System.Delete.Error.self) {
                try File.System.Delete.delete(at: subdir)
            }

            #expect(File.System.Stat.exists(at: subdir))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Delete non-empty directory with recursive option`() throws {
        try File.Directory.temporary { dir in

            let nested = dir.path / "a" / "b" / "c"
            try File.System.Create.Directory.create(at: nested, intermediates: .created)
            try File.System.Write.Atomic.write(
                [Byte](utf8: "file1"),
                to: dir.path / "a" / "file1.txt"
            )
            try File.System.Write.Atomic.write(
                [Byte](utf8: "file2"),
                to: dir.path / "a" / "b" / "file2.txt"
            )

            let targetDir = dir.path / "a"
            try File.System.Delete.delete(at: targetDir, contents: .deleted)

            #expect(!File.System.Stat.exists(at: targetDir))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Deleting a link to a directory, alone or in a tree, keeps what it points to`() throws {
        try File.Directory.temporary { dir in
            let target = dir.path / "target"
            try File.System.Create.Directory.create(at: target)
            try File.System.Write.Atomic.write([], to: target / "file")
            let alone = dir.path / "alone"
            try File.System.Link.Symbolic.create(at: alone, pointingTo: target)
            let tree = dir.path / "tree"
            try File.System.Create.Directory.create(at: tree)
            try File.System.Link.Symbolic.create(at: tree / "link", pointingTo: target)

            try File.System.Delete.delete(at: alone)
            try File.System.Delete.delete(at: tree, contents: .deleted)

            #expect(!File.System.Stat.isSymlink(at: alone))
            #expect(!File.System.Stat.exists(at: tree))
            #expect(File.System.Stat.isFile(at: target / "file"))
        }
    }

    @Test(.hang)
    func `Deleting a tree succeeds though its entries are deleted elsewhere meanwhile`() async throws {
        try await File.Directory.temporary { dir in
            for round in 0..<20 {
                let tree = dir.path / "tree\(round)"
                for folder in 0..<4 {
                    let nested = tree / "folder\(folder)"
                    try File.System.Create.Directory.create(at: nested, intermediates: .created)
                    for file in 0..<50 {
                        try File.System.Write.Atomic.write([], to: nested / "file\(file)", options: .init(durability: .none))
                    }
                }

                let failures = await withTaskGroup(of: File.System.Delete.Error?.self) { group in
                    for _ in 0..<4 {
                        group.addTask { @concurrent in
                            do throws(File.System.Delete.Error) {
                                try File.System.Delete.delete(at: tree, contents: .deleted)
                                return nil
                            } catch {
                                return error
                            }
                        }
                    }
                    return await group.reduce(into: []) { $0 += [$1].compactMap(\.self) }
                }

                for failure in failures {
                    #expect(failure.isNotFound)
                    if case .unlink = failure { Issue.record("a file deleted elsewhere failed the delete: \(failure)") }
                }
                #expect(!File.System.Stat.exists(at: tree))
            }
        }
    }

    @Test
    func `Options default values`() {
        let _ = File.System.Delete.Options()
    }

    @Test(.timeLimit(.minutes(1)))
    func `Delete file variant`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "variant.txt"
            try File.System.Write.Atomic.write([Byte](utf8: "test"), to: filePath)

            try File.System.Delete.delete(at: filePath)

            #expect(!File.System.Stat.exists(at: filePath))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Delete directory with options variant`() throws {
        try File.Directory.temporary { dir in
            let nested = dir.path / "nested" / "deep"
            try File.System.Create.Directory.create(at: nested, intermediates: .created)
            try File.System.Write.Atomic.write(
                [Byte](utf8: "content"),
                to: dir.path / "nested" / "file.txt"
            )

            let targetDir = dir.path / "nested"
            try File.System.Delete.delete(at: targetDir, contents: .deleted)

            #expect(!File.System.Stat.exists(at: targetDir))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `isNotFound semantic accessor`() throws {
        try File.Directory.temporary { dir in
            let missingPath = dir.path / "non-existing.txt"

            do throws(File.System.Delete.Error) {
                try File.System.Delete.delete(at: missingPath)
                Issue.record("Expected error for non-existing path")
            } catch {
                #expect(error.isNotFound)
                #expect(!error.isPermissionDenied)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `isDirectoryNotEmpty semantic accessor`() throws {
        try File.Directory.temporary { dir in
            let subdir = dir.path / "nonempty"
            try File.System.Create.Directory.create(at: subdir)
            try File.System.Write.Atomic.write([Byte](utf8: "content"), to: subdir / "file.txt")

            do throws(File.System.Delete.Error) {
                try File.System.Delete.delete(at: subdir)
                Issue.record("Expected error for non-empty directory")
            } catch {
                #expect(error.isDirectoryNotEmpty)
            }
        }
    }

    @Test
    func `isDirectory semantic accessor`() {

        let error = File.System.Delete.Error.unlink(.isDirectory)
        #expect(error.isDirectory)
        #expect(!error.isNotFound)
    }

    @Test
    func `isPermissionDenied semantic accessor`() {
        let error = File.System.Delete.Error.unlink(.permission)
        #expect(error.isPermissionDenied)
        #expect(!error.isNotFound)
    }
}

extension `File.System.Delete Tests`.Test.`Edge Case` {

    #if os(Linux) || os(Android)
        @Test(.timeLimit(.minutes(1)))
        func `Recursive delete removes a child whose name is not valid UTF-8`() throws {
            try File.Directory.temporary { dir in
                let parent = dir.path / "parent"
                try File.System.Create.Directory.create(at: parent)
                let bytes: [File.Path.Char] = [0xFF]
                try File.System.Create.Directory.create(at: parent / File.Path(bytes.span))
                let controlBytes: [File.Path.Char] = [0x61, 0x01]
                try File.System.Create.Directory.create(at: parent / File.Path(controlBytes.span))

                try File.System.Delete.delete(at: parent, contents: .deleted)

                #expect(!File.System.Stat.exists(at: parent))
            }
        }
    #endif

    #if !os(Windows)
        @Test(.timeLimit(.minutes(1)))
        func `Delete symlink to directory leaves target contents intact`() throws {
            try File.Directory.temporary { dir in
                let targetDir = dir.path / "target"
                try File.System.Create.Directory.create(at: targetDir)
                let targetFile = targetDir / "keep-me.txt"
                try File.System.Write.Atomic.write(
                    [Byte](utf8: "preserved"),
                    to: targetFile
                )

                let linkPath = dir.path / "link-to-target"
                try File.System.Link.Symbolic.create(at: linkPath, pointingTo: targetDir)

                try File.System.Delete.delete(at: linkPath, contents: .deleted)

                #expect(!File.System.Stat.exists(at: linkPath))

                #expect(File.System.Stat.exists(at: targetDir))
                #expect(File.System.Stat.exists(at: targetFile))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Delete symlink to directory without recursive also leaves target intact`() throws {
            try File.Directory.temporary { dir in
                let targetDir = dir.path / "target"
                try File.System.Create.Directory.create(at: targetDir)
                let targetFile = targetDir / "keep-me.txt"
                try File.System.Write.Atomic.write(
                    [Byte](utf8: "preserved"),
                    to: targetFile
                )

                let linkPath = dir.path / "link-to-target"
                try File.System.Link.Symbolic.create(at: linkPath, pointingTo: targetDir)

                try File.System.Delete.delete(at: linkPath)

                #expect(!File.System.Stat.exists(at: linkPath))
                #expect(File.System.Stat.exists(at: targetDir))
                #expect(File.System.Stat.exists(at: targetFile))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Delete dangling symlink succeeds`() throws {
            try File.Directory.temporary { dir in
                let missingTarget = dir.path / "does-not-exist"
                let linkPath = dir.path / "dangling-link"
                try File.System.Link.Symbolic.create(at: linkPath, pointingTo: missingTarget)

                try File.System.Delete.delete(at: linkPath)

                #expect(!File.System.Stat.exists(at: linkPath))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Recursive delete of tree containing symlinks removes links not targets`() throws {
            try File.Directory.temporary { dir in
                let targetDir = dir.path / "outside-target"
                try File.System.Create.Directory.create(at: targetDir)
                let targetFile = targetDir / "keep-me.txt"
                try File.System.Write.Atomic.write(
                    [Byte](utf8: "preserved"),
                    to: targetFile
                )

                let tree = dir.path / "tree"
                try File.System.Create.Directory.create(at: tree)
                try File.System.Write.Atomic.write(
                    [Byte](utf8: "data"),
                    to: tree / "file.txt"
                )

                let linkInTree = tree / "link-to-outside"
                try File.System.Link.Symbolic.create(at: linkInTree, pointingTo: targetDir)

                try File.System.Delete.delete(at: tree, contents: .deleted)

                #expect(!File.System.Stat.exists(at: tree))

                #expect(File.System.Stat.exists(at: targetDir))
                #expect(File.System.Stat.exists(at: targetFile))
            }
        }
    #endif
}

#if !os(Windows)
    extension `File.System.Delete Tests`.Test.Unit {
        @Test
        func `each cause answers only its own questions`() {
            typealias Failure = File.System.Delete.Error
            let questions: [KeyPath<Failure, Bool>] = [\.isNotFound, \.isPermissionDenied, \.isDirectory, \.isDirectoryNotEmpty]
            let answers: [(Failure, [KeyPath<Failure, Bool>])] = [
                (.stat(.platform(Error::Error(code: .ENOENT))), [\.isNotFound]),
                (.stat(.platform(Error::Error(code: .EACCES))), [\.isPermissionDenied]),
                (.stat(.platform(Error::Error(code: .EIO))), []),
                (.unlink(.notFound), [\.isNotFound]),
                (.unlink(.platform(Error::Error(code: .EIO))), []),
                (.unlink(.permission), [\.isPermissionDenied]),
                (.unlink(.notPermitted), [\.isPermissionDenied]),
                (.unlink(.isDirectory), [\.isDirectory]),
                (.rmdir(.notFound), [\.isNotFound]),
                (.rmdir(.permission), [\.isPermissionDenied]),
                (.rmdir(.notPermitted), [\.isPermissionDenied]),
                (.rmdir(.notEmpty), [\.isDirectoryNotEmpty]),
                (.directory(.notFound), [\.isNotFound]),
                (.directory(.permission), [\.isPermissionDenied]),
                (.directory(.io), []),
            ]
            for (error, expected) in answers {
                #expect(questions.filter { error[keyPath: $0] } == expected, "\(error)")
            }
        }
    }
#endif

#if !os(Windows)
    extension `File.System.Delete Tests`.Test.`Edge Case` {
        @Test(.timeLimit(.minutes(1)))
        func `a folder swapped for a link during a delete leaves the target untouched`() throws {
            try File.Directory.temporary { dir in
                let tree = dir.path / "tree"
                let target = dir.path / "target"
                try File.System.Create.Directory.create(at: tree / "inner", intermediates: .created)
                try File.System.Create.Directory.create(at: target)
                try File.System.Write.Atomic.write([Byte](utf8: "kept"), to: target / "file")

                var isSwapped = false
                try File.System.Delete.deleteRecursive(at: tree) { entry in
                    if !isSwapped {
                        isSwapped = true
                        do throws(any Swift.Error) {
                            try File.System.Move.move(from: tree / "inner", to: dir.path / "aside")
                            try File.System.Link.Symbolic.create(at: tree / "inner", pointingTo: "../target")
                        } catch {
                            Issue.record(error)
                        }
                    }
                    return entry.type
                }

                #expect(isSwapped)
                #expect(!File.System.Stat.exists(at: tree))
                #expect(try File(target / "file").read.bytes() == [Byte](utf8: "kept"))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a delete given a link to a folder removes nothing through it`() throws {
            try File.Directory.temporary { dir in
                let target = dir.path / "target"
                let link = dir.path / "link"
                try File.System.Create.Directory.create(at: target)
                try File.System.Write.Atomic.write([Byte](utf8: "kept"), to: target / "file")
                try File.System.Link.Symbolic.create(at: link, pointingTo: "target")

                #expect(throws: File.System.Delete.Error.self) {
                    try File.System.Delete.deleteRecursive(at: link)
                }
                #expect(try File(target / "file").read.bytes() == [Byte](utf8: "kept"))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a tree whose entry types are unknown is deleted`() throws {
            try File.Directory.temporary { dir in
                let tree = dir.path / "tree"
                try File.System.Create.Directory.create(at: tree / "a" / "b", intermediates: .created)
                try File.System.Write.Atomic.write([Byte](utf8: "text"), to: tree / "a" / "b" / "file")
                try File.System.Link.Symbolic.create(at: tree / "a" / "link", pointingTo: "b")

                try File.System.Delete.deleteRecursive(at: tree) { _ in nil }

                #expect(!File.System.Stat.exists(at: tree))
            }
        }
    }
#endif
