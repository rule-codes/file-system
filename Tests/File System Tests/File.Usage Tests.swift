import Binary
import Kernel
import Kernel_File
import Testing

@testable import File_System
@testable import File_System_Test_Support

#if Glob
    import Glob
#endif
#if Threads
    import Thread
#endif

private func bytes(_ text: Swift.String) -> [Byte] {
    Array(text.utf8).map(Byte.init(bitPattern:))
}

private func contents(of path: File.Path) throws -> [Byte] {
    try File.System.Read.Full.read(from: path) { span in
        var result: [Byte] = []
        for index in span.indices { result.append(span[index]) }
        return result
    }
}

private func component(_ name: Swift.String) throws -> File.Path.Component {
    try File.Path.Component(name)
}

enum `File.Usage Tests` {}

extension `File.Usage Tests` {
    @Suite
    struct Test {}
}

extension `File.Usage Tests`.Test {

    @Test(.timeLimit(.minutes(1)))
    func `write, copy, move and delete a file through its accessors`() throws {
        try File.Directory.temporary { dir in
            let source = File(dir.path / "source")
            try source.write.atomic("ab")
            #expect(try contents(of: source.path) == bytes("ab"))
            try source.write.atomic(contentsOf: bytes("cd"))
            #expect(try contents(of: source.path) == bytes("cd"))
            let span = bytes("ef")
            try source.write.atomic(span.span)
            #expect(try contents(of: source.path) == bytes("ef"))

            let copy = try source.copy.to(dir.path / "copy")
            #expect(try contents(of: copy.path) == bytes("ef"))

            let moved = try copy.move.to(dir.path / "moved")
            #expect(!copy.stat.exists)
            #expect(try contents(of: moved.path) == bytes("ef"))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a directory lists its files, directories and entries and says whether it exists`() throws {
        try File.Directory.temporary { dir in
            try File(dir.path / "file").write.atomic("x")
            try File.System.Create.Directory.create(at: dir.path / "folder")
            let directory = File.Directory(dir.path)

            #expect(try directory.files().map(\.name.string) == ["file"])
            #expect(try directory.directories().map(\.name.string) == ["folder"])
            #expect(try directory.entries().compactMap { Swift.String($0.name) }.sorted() == ["file", "folder"])
            #expect(directory.stat.exists)
            #expect(try directory.stat.available > 0)

            try File(dir.path / "file").delete()
            #expect(!File(dir.path / "file").stat.exists)
            #expect(throws: File.System.Delete.Error.self) { try File(dir.path / "file").delete() }
        }
    }

    #if Threads
        @Test(.timeLimit(.minutes(1)))
        func `a string written on a pool is at the path`() async throws {
            let executor = Thread.Pool.shared
            let directory = try File.Directory.Temporary.create(prefix: "fs-pool-write")
            defer { File.Directory.Temporary.remove(directory) }
            try await File(directory / "file").write.atomic("pooled", on: executor)
            #expect(try contents(of: directory / "file") == bytes("pooled"))
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `stat tells a file, a directory and a symbolic link apart`() throws {
        try File.Directory.temporary { dir in
            let file = File(dir.path / "file")
            try file.write.atomic("abc")
            let empty = File(dir.path / "empty")
            try empty.write.atomic("")
            let link = dir.path / "link"
            try File.System.Link.Symbolic.create(at: link, pointingTo: file.path)

            #expect(file.stat.exists)
            #expect(file.stat.isFile)
            #expect(!file.stat.isDirectory)
            #expect(!file.stat.isSymlink)
            #expect(try file.stat.size.underlying == 3)
            #expect(try !file.stat.isEmpty)
            #expect(try empty.stat.isEmpty)
            #expect(File(dir.path).stat.isDirectory)
            #expect(File(link).stat.isSymlink)

            #expect(File.System.Stat.isFile(at: file.path))
            #expect(!File.System.Stat.isFile(at: dir.path))
            #expect(!File.System.Stat.isFile(at: dir.path / "missing"))
            #expect(File.System.Stat.isSymlink(at: link))
            #expect(!File.System.Stat.isSymlink(at: file.path))
            #expect(!File.System.Stat.isSymlink(at: dir.path / "missing"))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a file and a directory name their parent, their name and their children`() throws {
        let root = File.Path("/")
        let directory = File.Directory(root)
        let child = try component("notes.txt")
        #expect(directory.parent == nil)
        #expect(directory.name.string == ".")
        #expect(File(root).parent == nil)
        #expect(File(root).name.string == ".")
        #expect(directory[child].path == root / child)
        #expect(directory[file: child].path == root / child)
        #expect(directory[directory: child].path == root / child)
        #expect(directory.subdirectory(child).path == root / child)
        #expect(directory.appending(child).path == root / child)
        #expect((directory / child).path == root / child)

        let file = File(root / child)
        #expect(file.parent?.path == root)
        #expect(file.name == child)
        #expect(file.extension?.string == "txt")
        #expect(file.stem?.string == "notes")
        #expect(file.appending(child).path == root / child / child)
        #expect((file / child).path == root / child / child)
        #expect(directory.subdirectory(child).parent?.path == root)
        #expect(directory.subdirectory(child).name == child)
        #if os(Windows)
            #expect(directory.description == "\\")
            #expect(directory.debugDescription == #"File.Directory("\\")"#)
        #else
            #expect(directory.description == "/")
            #expect(directory.debugDescription == "File.Directory(\"/\")")
        #endif
        #expect(root.parentOrSelf == root.parentOrSelf.parentOrSelf)
        let lone = File.Path("lone")
        #expect(File.System.Write.resolvePaths(lone).parent == ".")
    }

    #if Glob
        @Test(.timeLimit(.minutes(1)))
        func `glob files and directory names list what the directory holds`() throws {
            try File.Directory.temporary { dir in
                try File(dir.path / "one.txt").write.atomic("1")
                try File(dir.path / "two.bin").write.atomic("2")

                let pattern = try Glob.Pattern("*.txt")
                let files = try File.Directory(dir.path).glob.files(include: [pattern])
                #expect(files.map(\.name.string) == ["one.txt"])

                let names = try File.Directory.Contents.names(at: File.Directory(dir.path))
                #expect(names.compactMap { Swift.String($0) }.sorted() == ["one.txt", "two.bin"])

                var serialized: [Byte] = []
                File.Name.serialize(try #require(names.first { Swift.String($0) == "one.txt" }), into: &serialized)
                #expect(serialized == bytes("one.txt"))
            }
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `the kind of an entry read without following its link`() throws {
        try File.Directory.temporary { dir in
            let file = dir.path / "file"
            try File(file).write.atomic("x")
            let link = dir.path / "link"
            try File.System.Link.Symbolic.create(at: link, pointingTo: file)

            #expect(File.Directory.Entry.Kind(lstat: file) == .file)
            #expect(File.Directory.Entry.Kind(lstat: dir.path) == .directory)
            #expect(File.Directory.Entry.Kind(lstat: link) == .symbolicLink)
            #expect(File.Directory.Entry.Kind(lstat: dir.path / "missing") == .other)
            #expect(File.Directory.Entry.Kind(lstat: File.Path("/dev/null")) == .other)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a walk that follows links enters a linked directory once`() throws {
        try File.Directory.temporary { dir in
            let real = dir.path / "real"
            try File.System.Create.Directory.create(at: real)
            try File(real / "inside").write.atomic("x")
            try File.System.Link.Symbolic.create(at: dir.path / "linked", pointingTo: real)
            try File.System.Link.Symbolic.create(at: dir.path / "flink", pointingTo: real / "inside")

            let entries = try File.Directory(dir.path).walk(options: .init(followSymlinks: true))
            let names = entries.compactMap { Swift.String($0.name) }
            #expect(names.filter { $0 == "inside" }.count == 1)
            #expect(names.contains("linked"))
            #expect(names.contains("flink"))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a handle reports its position and rewinds`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "seek"
            try File(path).write.atomic("abcdef")
            var handle = try File.Handle.open(path, mode: .read)
            _ = try handle.seek(to: 3, from: .start)
            #expect(try handle.position() == 3)
            #expect(try handle.rewind() == 0)
            #expect(try handle.position() == 0)
            try handle.close()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a serializable value is written to a path and to a file`() throws {
        try File.Directory.temporary { dir in
            let value = File.System.Metadata.Ownership(uid: 1, gid: 2)
            var expected: [Byte] = []
            File.System.Metadata.Ownership.serialize(value, into: &expected)
            #expect(!expected.isEmpty)

            let first = dir.path / "first"
            try value.write(to: first)
            #expect(try contents(of: first) == expected)
            let second = File(dir.path / "second")
            try value.write(to: second)
            #expect(try contents(of: second.path) == expected)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `each streaming form leaves the bytes it was given at the path`() throws {
        try File.Directory.temporary { dir in
            let text = bytes("streamed")

            let chunked = dir.path / "a" / "chunked"
            try File.System.Write.Streaming.write([text, text], to: chunked, intermediates: .created)
            #expect(try contents(of: chunked) == text + text)

            let whole = dir.path / "whole"
            try File.System.Write.Streaming.write(text, to: whole)
            #expect(try contents(of: whole) == text)

            let slice = dir.path / "slice"
            try File.System.Write.Streaming.write(text[0..<4], to: slice)
            #expect(try contents(of: slice) == Array(text[0..<4]))

            let span = dir.path / "span"
            try File.System.Write.Streaming.write(text.span, to: span)
            #expect(try contents(of: span) == text)

            let filled = dir.path / "filled"
            var buffer = [Byte](repeating: Byte(bitPattern: 0), count: 8)
            var rounds = 0
            try File.System.Write.Streaming.write(to: filled, using: &buffer) { buffer in
                guard rounds == 0 else { return 0 }
                rounds += 1
                buffer.replaceSubrange(0..<text.count, with: text)
                return text.count
            }
            #expect(try contents(of: filled) == text)

            let opened = dir.path / "b" / "opened"
            let context = try File.System.Write.Streaming.open(path: opened, intermediates: .created, options: .init())
            try File.System.Write.Streaming.write(chunk: text.span, to: context)
            try File.System.Write.Streaming.commit(context)
            #expect(try contents(of: opened) == text)

            let appended = dir.path / "appended"
            try File.System.Write.Append.append(text, to: appended)
            try File.System.Write.Append.append(text, to: appended)
            #expect(try contents(of: appended) == text + text)

            #expect(throws: File.System.Write.Streaming.Error.self) {
                try File.System.Write.Streaming.write(text, to: whole / "below-a-file", intermediates: .created)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `the borrowed path forms leave the bytes they were given`() throws {
        try File.Directory.temporary { dir in
            let text = bytes("borrowed")

            let atomic = dir.path / "atomic"
            try File.System.Write.Atomic.write(text.span, to: atomic.view)
            #expect(try contents(of: atomic) == text)

            let chunked = dir.path / "chunked"
            try File.System.Write.Streaming.write([text, text], to: chunked.view)
            #expect(try contents(of: chunked) == text + text)

            let whole = dir.path / "whole"
            try File.System.Write.Streaming.write(text, to: whole.view)
            #expect(try contents(of: whole) == text)

            let span = dir.path / "span"
            try File.System.Write.Streaming.write(text.span, to: span.view)
            #expect(try contents(of: span) == text)

            let filled = dir.path / "filled"
            var buffer = [Byte](repeating: Byte(bitPattern: 0), count: 8)
            var rounds = 0
            try File.System.Write.Streaming.write(to: filled.view, using: &buffer) { buffer in
                guard rounds == 0 else { return 0 }
                rounds += 1
                buffer.replaceSubrange(0..<text.count, with: text)
                return text.count
            }
            #expect(try contents(of: filled) == text)

            let opened = dir.path / "opened"
            let context = try File.System.Write.Streaming.open(path: opened.view, options: .init())
            try File.System.Write.Streaming.write(chunk: text.span, to: context)
            try File.System.Write.Streaming.commit(context)
            #expect(try contents(of: opened) == text)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a recursive copy keeps a link or copies what it points to`() throws {
        try File.Directory.temporary { dir in
            let source = dir.path / "source"
            try File.System.Create.Directory.create(at: source)
            try File(source / "file").write.atomic("x")
            try File.System.Create.Directory.create(at: source / "nested")
            try File.System.Link.Symbolic.create(at: source / "file-link", pointingTo: source / "file")
            try File.System.Link.Symbolic.create(at: source / "directory-link", pointingTo: source / "nested")

            let kept = dir.path / "kept"
            try File.System.Copy.recursive(from: source, to: kept, options: .init(followSymlinks: false))
            #expect(File.System.Stat.isSymlink(at: kept / "file-link"))

            let followed = dir.path / "followed"
            try File.System.Copy.recursive(from: source, to: followed, options: .init(followSymlinks: true))
            #expect(File.System.Stat.isFile(at: followed / "file-link"))
            #expect(File.System.Stat.isDirectory(at: followed / "directory-link"))
        }
    }

    @Test
    func `a failure to list a source is the copy failure of its cause`() {
        let source = File.Path("/source")
        let cases: [(File.Directory.Contents.Error, Swift.String)] = [
            (.pathNotFound(source), "\(File.System.Copy.Error.sourceNotFound)"),
            (.permissionDenied(source), "\(File.System.Copy.Error.permissionDenied)"),
            (.notADirectory(source), "\(File.System.Copy.Error.isDirectory)"),
            (.readFailed(errno: 5, message: "bad"), "\(File.System.Copy.Error.operation("Directory read failed: bad"))"),
        ]
        for (input, expected) in cases {
            #expect("\(File.System.Copy.mapContentsError(input, source: source))" == expected)
        }
    }

    @Test
    func `a failure to remove the source after a cross-device move keeps its cause`() {
        #expect("\(File.System.Move.cleanupError(.unlink(.permission)))" == "\(Kernel.File.Delete.Error.permission)")
        #if os(Windows)
            let missing = Error::Error.Code.win32(2)
        #else
            let missing = Error::Error.Code.posix(2)
        #endif
        #expect("\(File.System.Move.cleanupError(.stat(.platform(.init(code: missing)))))" == "\(Kernel.File.Delete.Error.notFound)")
    }

    @Test
    func `each error's description names what failed`() {
        let path = File.Path("/named")
        #if os(Windows)
            let named = #"\named"#
        #else
            let named = "/named"
        #endif
        #expect(File.System.Parent.Check.Error.missing(path: path).description.contains(named))
        #expect(File.System.Parent.Check.Error.accessDenied(path: path).description.contains(named))
        #expect(File.System.Parent.Check.Error.notDirectory(path: path).description.contains(named))
        #expect(File.System.Parent.Check.Error.invalidPath(path: path).description.contains(named))
        #expect(File.System.Parent.Check.Error.networkPathNotFound(path: path).description.contains(named))
        #expect(File.System.Canonical.Error.resolution(.path(.notFound)).description.hasPrefix("Path canonicalization failed"))
        #expect(File.System.Read.Range.Error.open(.path(.notFound)).description.contains("\(Kernel.File.Open.Error.path(.notFound))"))
        #expect(File.System.Metadata.Permissions.Error.chmod(.path(.notFound)).description.hasPrefix("Chmod failed"))
        #expect(File.System.Metadata.Ownership.Error.chown(.path(.notFound)).description.hasPrefix("Chown failed"))
    }

    @Test
    func `a missing parent is told apart from another failure to create or link`() {
        #expect(File.System.Create.Directory.Error.mkdir(.notDirectory).isParentNotFound)
        #expect(File.System.Link.Symbolic.Error.symlink(.notDirectory).isParentNotFound)
    }
}
