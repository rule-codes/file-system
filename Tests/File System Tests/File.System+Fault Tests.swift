#if os(Linux) && (arch(x86_64) || arch(arm64))
    import File_System_Test_Support
    import Kernel
    import Kernel_File
    import Testing

    #if canImport(Glibc)
        import Glibc
    #elseif canImport(Musl)
        import Musl
    #endif

    @testable import File_System

    @Suite struct `File.System+Fault Tests` {
        private static let text = [Byte](utf8: "text")

        private static func names(in path: File.Path) throws -> Set<Swift.String> {
            Set(try File.Directory.Contents.names(at: File.Directory(path)).map { Swift.String(lossy: $0) })
        }

        private static func operation(_ error: (any Swift.Error)?) -> Swift.String? {
            guard case .operation(let message) = error as? File.System.Copy.Error else { return nil }
            return message
        }

        @Test(.timeLimit(.minutes(1)))
        func `a move to another volume takes a file, a folder and a link as they are`() throws {
            try File.Directory.temporary { dir in
                let file = dir.path / "file"
                try File.System.Write.Atomic.write(Self.text, to: file)
                try File.System.Metadata.Permissions.set([.owner.read], at: file)
                let folder = dir.path / "folder"
                try File.System.Create.Directory.create(at: folder)
                try File.System.Write.Atomic.write(Self.text, to: folder / "inside")
                try File.System.Link.Symbolic.create(at: folder / "link", pointingTo: "inside")
                let link = dir.path / "link"
                try File.System.Link.Symbolic.create(at: link, pointingTo: "nowhere")
                let moved = dir.path / "moved"
                try File.System.Create.Directory.create(at: moved)

                let error = try Kernel.Fault.rename.error(.EXDEV) {
                    try File.System.Move.move(from: file, to: moved / "file")
                    try File.System.Move.move(from: folder, to: moved / "folder")
                    try File.System.Move.move(from: link, to: moved / "link")
                }

                #expect(error == nil)
                #expect(try Self.names(in: dir.path) == ["moved"])
                #expect(try Self.names(in: moved) == ["file", "folder", "link"])
                #expect(try File(moved / "file").read.bytes() == Self.text)
                #expect(try File.System.Metadata.Permissions(at: moved / "file") == [.owner.read])
                #expect(try File(moved / "folder" / "inside").read.bytes() == Self.text)
                #expect(try File.System.Link.Read.Target.target(of: moved / "folder" / "link") == "inside")
                #expect(try File.System.Link.Read.Target.target(of: moved / "link") == "nowhere")
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a move to another volume replaces a file only when it may`() throws {
            try File.Directory.temporary { dir in
                let source = dir.path / "source"
                let destination = dir.path / "destination"
                try File.System.Write.Atomic.write(Self.text, to: source)
                try File.System.Write.Atomic.write([Byte](utf8: "old"), to: destination)

                #expect(throws: File.System.Move.Error.copy(.destinationExists)) {
                    try File.System.Move.copyAndDelete(from: source, to: destination, options: .init())
                }
                #expect(try File(destination).read.bytes() == [Byte](utf8: "old"))
                #expect(try File(source).read.bytes() == Self.text)

                try File.System.Move.copyAndDelete(from: source, to: destination, options: .init(overwrite: true))
                #expect(try File(destination).read.bytes() == Self.text)
                #expect(try Self.names(in: dir.path) == ["destination"])

                #expect(throws: File.System.Move.Error.copy(.sourceNotFound)) {
                    try File.System.Move.copyAndDelete(from: source, to: destination, options: .init())
                }
            }
        }

        @Test(
            .timeLimit(.minutes(1)),
            arguments: [
                (.unlink, .EACCES, .permission), (.removal, .EACCES, .permission),
                (.removal, .ENOENT, .notFound), (.removal, .EIO, .platform(Error::Error(code: .io))),
            ] as [(Kernel.Fault, Error::Error.Code, Kernel.File.Delete.Error)]
        )
        func `a move to another volume says when its source stays`(
            fault: Kernel.Fault,
            code: Error::Error.Code,
            cause: Kernel.File.Delete.Error
        ) throws {
            try File.Directory.temporary { dir in
                try File.System.Write.Atomic.write(Self.text, to: dir.path / "file")
                try File.System.Create.Directory.create(at: dir.path / "folder")
                let source = fault == .unlink ? dir.path / "file" : dir.path / "folder"
                let destination = dir.path / "destination"
                let error = try fault.error(code) {
                    try File.System.Move.copyAndDelete(from: source, to: destination, options: .init())
                }
                #expect(error as? File.System.Move.Error == .cleanup(cause))
                #expect(File.System.Stat.exists(at: source))
                #expect(File.System.Stat.exists(at: destination))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a move to another volume of a folder with a pipe fails and leaves the folder whole`() throws {
            try File.Directory.temporary { dir in
                let folder = dir.path / "folder"
                try File.System.Create.Directory.create(at: folder)
                try File.System.Write.Atomic.write(Self.text, to: folder / "file")
                try #require(unsafe mkfifo(Swift.String(folder / "pipe"), 0o600) == 0)
                let error = try Kernel.Fault.rename.error(.EXDEV) {
                    try File.System.Move.move(from: folder, to: dir.path / "moved")
                }
                #expect(error is File.System.Move.Error)
                #expect(try Self.names(in: folder) == ["file", "pipe"])
                #expect(try Self.names(in: dir.path) == ["folder"])
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a move to another volume keeps its source when the copy cannot be forced to disk`() throws {
            try File.Directory.temporary { dir in
                let folder = dir.path / "folder"
                try File.System.Create.Directory.create(at: folder)
                try File.System.Write.Atomic.write(Self.text, to: folder / "file")
                let error = try Kernel.Fault.flush.error(.EIO) {
                    try File.System.Move.copyAndDelete(from: folder, to: dir.path / "moved", options: .init())
                }
                #expect(error is File.System.Move.Error)
                #expect(try Self.names(in: folder) == ["file"])
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `every file the package opens for itself is closed in a child process`() throws {
            try File.Directory.temporary { dir in
                let file = dir.path / "file"
                try File.System.Create.Directory.create(at: dir.path / "folder" / "inside", intermediates: .created)
                let error = try Kernel.Fault.inheritable.error(.EACCES) {
                    try File.System.Write.Atomic.write(Self.text, to: file)
                    try File.System.Write.Append.append(Self.text.span, to: file)
                    _ = try File.System.Read.Full.read(from: file) { $0.count }
                    _ = try File.System.Read.Range.bytes(at: file, from: 0, count: 4)
                    try File.System.Copy.copy(from: file, to: dir.path / "copy")
                    try File.System.Delete.delete(at: dir.path / "folder", contents: .deleted)
                }
                #expect(error == nil, "\(String(describing: error))")
            }
        }

        @Test(.timeLimit(.minutes(1)), arguments: [Kernel.Fault.flush, .flushData])
        func `a write without durability asks for no flush`(fault: Kernel.Fault) throws {
            try File.Directory.temporary { dir in
                let error = try fault.error(.EIO) {
                    try File.System.Write.Atomic.write(Self.text, to: dir.path / "file", options: .init(durability: .none))
                }
                #expect(error == nil)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a free move numbers a taken name that has no folder`() throws {
            let error = try Kernel.Fault.rename.error(.EEXIST) {
                let path = try File.System.Move.free(from: "file 2", to: "file")
                #expect(path == "file 2")
            }
            #expect(error == nil)
        }

        @Test(.timeLimit(.minutes(1)))
        func `a folder that cannot be listed is neither deleted nor copied`() throws {
            try File.Directory.temporary { dir in
                let folder = dir.path / "folder"
                try File.System.Create.Directory.create(at: folder)
                let deleteError = try Kernel.Fault.list.error(.EIO) {
                    try File.System.Delete.delete(at: folder, contents: .deleted)
                }
                if case .directory = deleteError as? File.System.Delete.Error {} else { Issue.record("\(String(describing: deleteError))") }
                #expect(File.System.Stat.isDirectory(at: folder))
                let copyError = try Kernel.Fault.list.error(.EIO) {
                    try File.System.Copy.recursive(from: folder, to: dir.path / "copy")
                }
                #expect(Self.operation(copyError)?.hasPrefix("Directory read failed") == true)
            }
        }

        @Test(
            .timeLimit(.minutes(1)),
            arguments: [
                (.removal, "Failed to remove existing destination"), (.folder, "Failed to create destination directory"),
                (.target, "symlink read failed"), (.link, "symlink create failed"),
            ] as [(Kernel.Fault, Swift.String)]
        )
        func `a copy of a folder names the step that failed`(fault: Kernel.Fault, step: Swift.String) throws {
            try File.Directory.temporary { dir in
                let source = dir.path / "source"
                let destination = dir.path / "destination"
                try File.System.Create.Directory.create(at: source)
                try File.System.Link.Symbolic.create(at: source / "link", pointingTo: "nowhere")
                if fault == .removal { try File.System.Create.Directory.create(at: destination) }
                let error = try fault.error(.EIO) {
                    try File.System.Copy.recursive(from: source, to: destination, options: .init(overwrite: true, followSymlinks: false))
                }
                #expect(Self.operation(error)?.hasPrefix(step) == true)
                #expect(File.System.Stat.exists(at: destination) == (fault == .removal))
                #expect(try Self.names(in: source) == ["link"])
            }
        }

        @Test(.timeLimit(.minutes(1)), arguments: [Kernel.Fault.mode, .times])
        func `a copy of a folder stands though its mode or times cannot be kept`(fault: Kernel.Fault) throws {
            try File.Directory.temporary { dir in
                let source = dir.path / "source"
                try File.System.Create.Directory.create(at: source / "inside", intermediates: .created)
                let error = try fault.error(.EPERM) {
                    try File.System.Copy.recursive(from: source, to: dir.path / "copy")
                }
                #expect(error == nil)
                #expect(try Self.names(in: dir.path / "copy") == ["inside"])
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a link that cannot be read is told apart from a file that is no link`() throws {
            try File.Directory.temporary { dir in
                let link = dir.path / "link"
                try File.System.Link.Symbolic.create(at: link, pointingTo: "nowhere")
                let error = try Kernel.Fault.target.error(.EACCES) { _ = try File.System.Link.Read.Target.target(of: link) }
                #expect(error as? File.System.Link.Read.Target.Error == .readlink(.permission))
            }
        }

        @Test(
            .timeLimit(.minutes(1)),
            arguments: [
                (.EACCES, .accessDenied(path: "/")), (.ENOTDIR, .notDirectory(path: "/")), (.ENOENT, .missing(path: "/")),
                (.EIO, .statFailed(path: "/", operation: .stat, code: .EIO)),
            ] as [(Error::Error.Code, File.System.Parent.Check.Error)]
        )
        func `a folder that cannot be looked at says why`(code: Error::Error.Code, expected: File.System.Parent.Check.Error) throws {
            let error = try Kernel.Fault.status.error(code) { try File.System.Parent.Check.verify("/", intermediates: .required) }
            #expect(error as? File.System.Parent.Check.Error == expected)
        }

        @Test(.timeLimit(.minutes(1)), arguments: [Error::Error.Code.EACCES, .ENOTDIR, .EIO])
        func `a write carries the code of the look at its folder that failed`(code: Error::Error.Code) throws {
            try File.Directory.temporary { dir in
                let error = try Kernel.Fault.status.error(code) {
                    try File.System.Write.Atomic.write(Self.text, to: dir.path / "file", intermediates: .created)
                }
                if case .parentVerificationFailed(dir.path, code, _) = error as? File.System.Write.Atomic.Error {
                } else {
                    Issue.record("\(String(describing: error))")
                }
                #expect(try Self.names(in: dir.path) == [])
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a creation time that the kernel cannot give is none`() throws {
            try File.Directory.temporary { dir in
                let error = try Kernel.Fault.creation.error(.ENOSYS) {
                    let made = try File.System.Stat.creation(at: dir.path)
                    #expect(made == nil)
                }
                #expect(error == nil)
                #expect(try File.System.Stat.creation(at: "/proc/self/status") == nil)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a call that a signal interrupts is made again`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                let append = try Kernel.Fault.write.error(.EINTR, onCall: 0) {
                    try File.System.Write.Append.append(Self.text.span, to: path)
                }
                #expect(append == nil)
                #expect(try File(path).read.bytes() == Self.text)
                let read = try Kernel.Fault.pread.error(.EINTR, onCall: 0) {
                    let bytes = try File(path).read.bytes()
                    #expect(bytes == Self.text)
                }
                #expect(read == nil)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a write that would have to wait is made again`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                let error = try Kernel.Fault.write.error(.EAGAIN, onCall: 0) {
                    try File.System.Write.Atomic.write(Self.text, to: path)
                }
                #expect(error == nil)
                #expect(try File(path).read.bytes() == Self.text)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a read tells a folder from another path that does not open`() throws {
            try File.Directory.temporary { dir in
                let folder = try Kernel.Fault.open.error(.EIO) { _ = try File(dir.path).read.bytes() }
                #expect(folder as? File.System.Read.Full.Error == .isDirectory(dir.path))
                let missing = try Kernel.Fault.open.error(.EIO) { _ = try File(dir.path / "missing").read.bytes() }
                #expect(missing as? File.System.Read.Full.Error == .open(.platform(Error::Error(code: .EIO))))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a range is read though the size of its file is not known`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "file"
                let bytes = [Byte](repeating: Byte(bitPattern: 7), count: 100_000)
                try File.System.Write.Atomic.write(bytes, to: path)
                let error = try Kernel.Fault.stat.error(.EIO) {
                    let range = try File(path).read.bytes(from: .init(0), count: .init(200_000))
                    #expect(range == bytes)
                }
                #expect(error == nil)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `an account without a home has no support folder and no trash`() async {
            await #expect(processExitsWith: .success) {
                for name in ["HOME", "XDG_DATA_HOME"] { unsafe unsetenv(name) }
                let support = try Kernel.Fault.open.error(.EACCES) { _ = try File.Path.Application.support }
                #expect(support as? File.Path.Error == .empty)
                let trash = try Kernel.Fault.open.error(.EACCES) { _ = try File.System.Trash.move("/") }
                #expect(trash as? File.System.Trash.Error == .unavailable)
                try File.Directory.temporary { dir in
                    let error = try Kernel.Fault.open.error(.EACCES) { _ = try File.System.Trash.move(dir.path) }
                    #expect(error as? File.System.Trash.Error == .unavailable)
                    #expect(File.System.Stat.isDirectory(at: dir.path))
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a file that cannot be moved to the trash says why, and leaves no record`() async {
            await #expect(processExitsWith: .success) {
                try File.Directory.temporary { dir in
                    let path = dir.path / "Report.txt"
                    let trash = dir.path / "data" / "Trash"
                    unsafe setenv("XDG_DATA_HOME", (dir.path / "data").string, 1)
                    try File(path).write.atomic("kept")
                    for (code, expected) in [(.ENOENT, .missing), (.EACCES, .forbidden), (.EIO, .unavailable)]
                        as [(Error::Error.Code, File.System.Trash.Error)]
                    {
                        let error = try Kernel.Fault.rename.error(code, onCall: 1) { _ = try File.System.Trash.move(path) }
                        #expect(error as? File.System.Trash.Error == expected)
                        #expect(File.System.Stat.exists(at: path))
                        #expect(try Self.names(in: trash / "info").isEmpty)
                        #expect(try Self.names(in: trash / "files").isEmpty)
                    }
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a record that cannot be taken back does not stop the next name`() async {
            await #expect(processExitsWith: .success) {
                try File.Directory.temporary { dir in
                    let path = dir.path / "Report.txt"
                    let trash = dir.path / "data" / "Trash"
                    unsafe setenv("XDG_DATA_HOME", (dir.path / "data").string, 1)
                    try File.System.Create.Directory.create(at: trash / "files", intermediates: .created)
                    try File(trash / "files" / "Report.txt").write.atomic("taken")
                    try File(path).write.atomic("moved")
                    let error = try Kernel.Fault.unlink.error(.EIO) {
                        let moved = try File.System.Trash.move(path)
                        #expect(moved == trash / "files" / "Report 2.txt")
                    }
                    #expect(error == nil)
                    #expect(try Self.names(in: trash / "info") == ["Report.txt.trashinfo", "Report 2.txt.trashinfo"])
                }
            }
        }
    }
#endif
