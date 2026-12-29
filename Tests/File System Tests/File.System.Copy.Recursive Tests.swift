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

enum `File.System.Copy.Recursive Tests` {}

extension `File.System.Copy.Recursive Tests` {
    @Suite
    struct `File.System.Copy.recursive` {

        @Test(.timeLimit(.minutes(1)))
        func `Copy empty directory`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source"
                let destPath = dir.path / "dest"

                try File.System.Create.Directory.create(at: sourcePath)

                try File.System.Copy.recursive(from: sourcePath, to: destPath)

                #expect(File.System.Stat.exists(at: destPath))
                #expect(try File.System.Stat.info(at: destPath).type == .directory)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Copy directory with single file`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source"
                let destPath = dir.path / "dest"

                try File.System.Create.Directory.create(at: sourcePath)
                let filePath = sourcePath / "test.txt"
                let fileBytes = ([1, 2, 3, 4, 5] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(fileBytes.span, to: filePath)

                try File.System.Copy.recursive(from: sourcePath, to: destPath)

                #expect(File.System.Stat.exists(at: destPath))

                let copiedFile = destPath / "test.txt"
                #expect(File.System.Stat.exists(at: copiedFile))

                let copiedData = try File.System.Read.Full.read(from: copiedFile) {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
                #expect(copiedData == ([1, 2, 3, 4, 5] as [UInt8]).map(Byte.init(bitPattern:)))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Copy directory with nested subdirectories`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source"
                let destPath = dir.path / "dest"

                let dirA = sourcePath / "a"
                let dirB = dirA / "b"

                try File.System.Create.Directory.create(at: dirB, intermediates: .created)

                let filePath = dirB / "c.txt"
                let fileBytes = ([10, 20, 30] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(fileBytes.span, to: filePath)

                let rootFile = sourcePath / "root.txt"
                let rootFileBytes = ([99] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(rootFileBytes.span, to: rootFile)

                try File.System.Copy.recursive(from: sourcePath, to: destPath)

                #expect(File.System.Stat.exists(at: destPath))
                #expect(File.System.Stat.exists(at: destPath / "a"))
                #expect(File.System.Stat.exists(at: destPath / "a" / "b"))
                #expect(File.System.Stat.exists(at: destPath / "a" / "b" / "c.txt"))
                #expect(File.System.Stat.exists(at: destPath / "root.txt"))

                let copiedData = try File.System.Read.Full.read(from: destPath / "a" / "b" / "c.txt") {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
                #expect(copiedData == ([10, 20, 30] as [UInt8]).map(Byte.init(bitPattern:)))

                let rootData = try File.System.Read.Full.read(from: destPath / "root.txt") {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
                #expect(rootData == ([99] as [UInt8]).map(Byte.init(bitPattern:)))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Copy preserves source directory`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source"
                let destPath = dir.path / "dest"

                try File.System.Create.Directory.create(at: sourcePath)
                let filePath = sourcePath / "test.txt"
                let fileBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(fileBytes.span, to: filePath)

                try File.System.Copy.recursive(from: sourcePath, to: destPath)

                #expect(File.System.Stat.exists(at: sourcePath))
                #expect(File.System.Stat.exists(at: filePath))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Copy with overwrite option`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source"
                let destPath = dir.path / "dest"

                try File.System.Create.Directory.create(at: sourcePath)
                let sourceBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(sourceBytes.span, to: sourcePath / "new.txt")

                try File.System.Create.Directory.create(at: destPath)
                let destBytes = ([99] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(destBytes.span, to: destPath / "old.txt")

                let options = File.System.Copy.Options(overwrite: true)
                try File.System.Copy.recursive(from: sourcePath, to: destPath, options: options)

                #expect(File.System.Stat.exists(at: destPath / "new.txt"))
                #expect(!File.System.Stat.exists(at: destPath / "old.txt"))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Copy without overwrite throws when destination exists`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source"
                let destPath = dir.path / "dest"

                try File.System.Create.Directory.create(at: sourcePath)
                try File.System.Create.Directory.create(at: destPath)

                let options = File.System.Copy.Options(overwrite: false)
                #expect(throws: File.System.Copy.Error.self) {
                    try File.System.Copy.recursive(from: sourcePath, to: destPath, options: options)
                }
            }
        }

        @Test
        func `Options default values`() {
            let options = File.System.Copy.Options()
            #expect(options.overwrite == false)
            #expect(options.attributes == true)
            #expect(options.followSymlinks == true)
        }

        @Test(.timeLimit(.minutes(1)))
        func `Copy non-existent source throws sourceNotFound`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "non-existent"
                let destPath = dir.path / "dest"

                #expect(throws: File.System.Copy.Error.self) {
                    try File.System.Copy.recursive(from: sourcePath, to: destPath)
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Copy to existing directory without overwrite throws destinationExists`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source"
                let destPath = dir.path / "dest"

                try File.System.Create.Directory.create(at: sourcePath)
                try File.System.Create.Directory.create(at: destPath)

                #expect(throws: File.System.Copy.Error.destinationExists) {
                    try File.System.Copy.recursive(from: sourcePath, to: destPath)
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Copy file delegates to file copy`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source.txt"
                let destPath = dir.path / "dest.txt"

                let sourceBytes = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))

                try File.System.Write.Atomic.write(sourceBytes.span, to: sourcePath)

                try File.System.Copy.recursive(from: sourcePath, to: destPath)

                #expect(File.System.Stat.exists(at: destPath))
                let data = try File.System.Read.Full.read(from: destPath) {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
                #expect(data == ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:)))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Copy directory with many files`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source"
                let destPath = dir.path / "dest"

                try File.System.Create.Directory.create(at: sourcePath)

                for i in (0..<10) {
                    let filePath = try sourcePath.appending("file\(i).txt")
                    let bytes: [Byte] = [Byte(UInt8(i))]
                    try File.System.Write.Atomic.write(bytes.span, to: filePath)
                }

                try File.System.Copy.recursive(from: sourcePath, to: destPath)

                for i in (0..<10) {
                    let filePath = try destPath.appending("file\(i).txt")
                    #expect(File.System.Stat.exists(at: filePath))
                    let data = try File.System.Read.Full.read(from: filePath) {
                        $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                    }
                    #expect(data == [Byte(UInt8(i))])
                }
            }
        }

        #if os(Linux) || os(Android)
            @Test(.timeLimit(.minutes(1)))
            func `Copy includes a child directory whose name is not valid UTF-8`() throws {
                try File.Directory.temporary { dir in
                    let sourcePath = dir.path / "source"
                    let destPath = dir.path / "dest"
                    try File.System.Create.Directory.create(at: sourcePath)
                    let bytes: [File.Path.Char] = [0xFF]
                    let name = File.Path(bytes.span)
                    try File.System.Create.Directory.create(at: sourcePath / name)

                    try File.System.Copy.recursive(from: sourcePath, to: destPath)

                    #expect(try File.System.Stat.info(at: destPath / name).type == .directory)
                }
            }
        #endif

        @Test(.timeLimit(.minutes(1)))
        func `Copy deeply nested directory structure`() throws {
            try File.Directory.temporary { dir in
                let sourcePath = dir.path / "source"
                let destPath = dir.path / "dest"

                var currentPath = sourcePath
                for i in (1...5) {
                    let component = File.Path.Component(unchecked: "\(i)")
                    currentPath = currentPath.appending(component)
                }

                try File.System.Create.Directory.create(at: currentPath, intermediates: .created)
                let currentBytes = ([42] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(currentBytes.span, to: currentPath / "file.txt")

                try File.System.Copy.recursive(from: sourcePath, to: destPath)

                var destFile = destPath
                for name in ["1", "2", "3", "4", "5", "file.txt"] {
                    destFile = destFile.appending(try File.Path.Component(name))
                }
                #expect(File.System.Stat.exists(at: destFile))
            }
        }
    }
}

#if !os(Windows)
    extension `File.System.Copy.Recursive Tests`.`File.System.Copy.recursive` {

        @Test(.timeLimit(.minutes(1)))
        func `A pipe is left out, also behind a link that is followed`() throws {
            try File.Directory.temporary { dir in
                let source = dir.path / "source"
                try File.System.Create.Directory.create(at: source)
                try #require(unsafe mkfifo(Swift.String(source / "pipe"), 0o600) == 0)
                try File.System.Link.Symbolic.create(at: source / "link", pointingTo: "pipe")
                try File.System.Write.Atomic.write([Byte](utf8: "text"), to: source / "file")

                try File.System.Copy.recursive(from: source, to: dir.path / "copy")

                let names = try File.Directory.Contents.names(at: File.Directory(dir.path / "copy"))
                #expect(names.map { Swift.String(lossy: $0) } == ["file"])
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `A link to nowhere that is followed ends the copy and leaves none`() throws {
            try File.Directory.temporary { dir in
                let source = dir.path / "source"
                try File.System.Create.Directory.create(at: source)
                try File.System.Link.Symbolic.create(at: source / "link", pointingTo: "nowhere")
                #expect(throws: File.System.Copy.Error.sourceNotFound) {
                    try File.System.Copy.recursive(from: source, to: dir.path / "copy")
                }
                #expect(!File.System.Stat.exists(at: dir.path / "copy"))
            }
        }

        @Test(.timeLimit(.minutes(1)), arguments: [true, false])
        func `A folder keeps its mode and times when asked`(isKept: Bool) throws {
            try File.Directory.temporary { dir in
                let source = dir.path / "source"
                try File.System.Create.Directory.create(at: source, options: .init(permissions: [.owner.all]))
                try File.System.Write.Atomic.write([Byte](utf8: "text"), to: source / "file")
                let past = try Time.Instant(secondsSinceUnixEpoch: 1_000_000_000, nanosecondFraction: 0)
                try Kernel.File.Times.set(access: past, modification: past, at: source.view)

                try File.System.Copy.recursive(from: source, to: dir.path / "copy", options: .init(attributes: isKept))

                let info = try File.System.Stat.info(at: dir.path / "copy")
                #expect((info.permissions == [.owner.all]) == isKept)
                #expect((info.times.access == past) == isKept)
                #expect((info.times.modification == past) == isKept)
            }
        }
    }
#endif

#if !os(Windows)
    extension `File.System.Copy.Recursive Tests`.`File.System.Copy.recursive` {
        @Test(.timeLimit(.minutes(1)))
        func `A folder without write permission is copied with its contents and mode`() throws {
            try File.Directory.temporary { dir in
                let source = dir.path / "source"
                let inner = source / "inner"
                let copy = dir.path / "copy"
                try File.System.Create.Directory.create(at: inner, intermediates: .created)
                try File.System.Write.Atomic.write([Byte](utf8: "text"), to: inner / "file")
                let readOnly: File.System.Metadata.Permissions = [.owner.read, .owner.execute]
                try File.System.Metadata.Permissions.set(readOnly, at: inner)
                try File.System.Metadata.Permissions.set(readOnly, at: source)
                defer {
                    for folder in [source, inner, copy, copy / "inner"] {
                        do { try File.System.Metadata.Permissions.set([.owner.read, .owner.write, .owner.execute], at: folder) } catch {}
                    }
                }

                try File.System.Copy.recursive(from: source, to: copy)

                #expect(try File(copy / "inner" / "file").read.bytes() == [Byte](utf8: "text"))
                #expect(try File.System.Metadata.Permissions(at: copy) == readOnly)
                #expect(try File.System.Metadata.Permissions(at: copy / "inner") == readOnly)
            }
        }
    }
#endif
