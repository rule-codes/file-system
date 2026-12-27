import File_System_Test_Support
import Kernel
import Standard_Library_Extensions_Test_Support
import Tagged
import Testing

@testable import File_System

#if os(Linux)
    import Linux_Kernel
#endif

enum `File.System.Stat Tests` {}

extension `File.System.Stat Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Stat Tests`.Test.Unit {

    @Test(.timeLimit(.minutes(1)))
    func `exists returns true for existing file`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            try File.System.Write.Atomic.write([Byte](utf8: "test"), to: filePath)

            #expect(File.System.Stat.exists(at: filePath) == true)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `exists returns true for existing directory`() throws {
        try File.Directory.temporary { dir in
            let subDir = dir.path / "subdir"
            try File.System.Create.Directory.create(at: subDir)

            #expect(File.System.Stat.exists(at: subDir) == true)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `exists returns false for non-existing path`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "non-existing"
            #expect(File.System.Stat.exists(at: filePath) == false)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `info returns regular type for file`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            try File.System.Write.Atomic.write([Byte](utf8: "test"), to: filePath)

            let info = try File.System.Stat.info(at: filePath)
            #expect(info.type == .regular)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `info returns directory type for directory`() throws {
        try File.Directory.temporary { dir in
            let subDir = dir.path / "subdir"
            try File.System.Create.Directory.create(at: subDir)

            let info = try File.System.Stat.info(at: subDir)
            #expect(info.type == .directory)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `info throws for non-existing path`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "non-existing"
            #expect(throws: Kernel.File.Stats.Error.self) {
                _ = try File.System.Stat.info(at: filePath)
            }
        }
    }

    #if !os(Windows)
        @Test(.timeLimit(.minutes(1)))
        func `info(followSymlinks: false) returns symbolicLink type for symlink`() throws {
            try File.Directory.temporary { dir in
                let targetPath = dir.path / "target.txt"
                let linkPath = dir.path / "link"

                try File.System.Write.Atomic.write(
                    [Byte](utf8: "test"),
                    to: targetPath
                )
                try File.System.Link.Symbolic.create(at: linkPath, pointingTo: targetPath)

                let info = try File.System.Stat.info(at: linkPath, links: .unfollowed)
                #expect(info.type == .symbolicLink)
            }
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `info(followSymlinks: false) returns regular type for file (not symlink)`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            try File.System.Write.Atomic.write([Byte](utf8: "test"), to: filePath)

            let info = try File.System.Stat.info(at: filePath, links: .unfollowed)
            #expect(info.type == .regular)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `info(followSymlinks: false) returns directory type for directory (not symlink)`() throws {
        try File.Directory.temporary { dir in
            let subDir = dir.path / "subdir"
            try File.System.Create.Directory.create(at: subDir)

            let info = try File.System.Stat.info(at: subDir, links: .unfollowed)
            #expect(info.type == .directory)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `info returns correct type for file`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            try File.System.Write.Atomic.write(
                [Byte](utf8: "Hello, World!"),
                to: filePath
            )

            let info = try File.System.Stat.info(at: filePath)

            #expect(info.type == .regular)
            #expect(info.size == 13)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `info returns correct type for directory`() throws {
        try File.Directory.temporary { dir in
            let subDir = dir.path / "subdir"
            try File.System.Create.Directory.create(at: subDir)

            let info = try File.System.Stat.info(at: subDir)
            #expect(info.type == .directory)
        }
    }

    #if !os(Windows)

        @Test(.timeLimit(.minutes(1)))
        func `info returns correct type for symlink`() throws {
            try File.Directory.temporary { dir in
                let targetPath = dir.path / "target.txt"
                let linkPath = dir.path / "link"

                try File.System.Write.Atomic.write(
                    [Byte](utf8: "test"),
                    to: targetPath
                )
                try File.System.Link.Symbolic.create(at: linkPath, pointingTo: targetPath)

                let info = try File.System.Stat.info(at: linkPath)

                #expect(info.type == .regular)
            }
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `async exists works`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            try File.System.Write.Atomic.write([Byte](utf8: "test"), to: filePath)

            let exists = File.System.Stat.exists(at: filePath)
            #expect(exists == true)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `async info returns regular type for file`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            try File.System.Write.Atomic.write([Byte](utf8: "test"), to: filePath)

            let info = try File.System.Stat.info(at: filePath)
            #expect(info.type == .regular)
        }
    }

    #if !os(Windows)

        @Test(.timeLimit(.minutes(1)))
        func `info(followSymlinks: false) returns symbolicLink type for symlink (Handle API)`()
            throws
        {
            try File.Directory.temporary { dir in
                let targetPath = dir.path / "target.txt"
                let linkPath = dir.path / "link"

                var handle = try File.Handle.open(
                    targetPath,
                    mode: .write,
                    options: [.create, .execClose]
                )
                do {
                    let bytes: [Byte] = [Byte](utf8: "test")
                    try handle.write(bytes.span)
                }
                try handle.close()

                try File.System.Link.Symbolic.create(at: linkPath, pointingTo: targetPath)

                let lstatInfo = try File.System.Stat.info(at: linkPath, links: .unfollowed)
                #expect(lstatInfo.type == .symbolicLink)

                let statInfo = try File.System.Stat.info(at: linkPath)
                #expect(statInfo.type == .regular)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `info(followSymlinks: false) returns different inode than info for symlink`() throws {
            try File.Directory.temporary { dir in
                let targetPath = dir.path / "target.txt"
                let linkPath = dir.path / "link"

                var handle = try File.Handle.open(
                    targetPath,
                    mode: .write,
                    options: [.create, .execClose]
                )
                do {
                    let bytes: [Byte] = [Byte](utf8: "test")
                    try handle.write(bytes.span)
                }
                try handle.close()

                try File.System.Link.Symbolic.create(at: linkPath, pointingTo: targetPath)

                let lstatInfo = try File.System.Stat.info(at: linkPath, links: .unfollowed)

                let statInfo = try File.System.Stat.info(at: linkPath)
                let targetInfo = try File.System.Stat.info(at: targetPath)

                #expect(lstatInfo.inode != targetInfo.inode)

                #expect(statInfo.inode == targetInfo.inode)
            }
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `info(followSymlinks: false) same as info for regular file`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "regular.txt"

            var handle = try File.Handle.open(
                filePath,
                mode: .write,
                options: [.create, .execClose]
            )
            do {
                let bytes: [Byte] = [Byte](utf8: "test content")
                try handle.write(bytes.span)
            }
            try handle.close()

            let lstatInfo = try File.System.Stat.info(at: filePath, links: .unfollowed)
            let statInfo = try File.System.Stat.info(at: filePath)

            #expect(lstatInfo.type == statInfo.type)
            #expect(lstatInfo.inode == statInfo.inode)
            #expect(lstatInfo.size == statInfo.size)
        }
    }
}

struct `File.System.Stat Creation Tests` {
    @Test(.hang)
    func `A file is made no later than it is changed, and a missing one gives an error`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "made.txt"

            #expect(throws: (any Swift.Error).self) { try File.System.Stat.creation(at: path) }

            try File.System.Write.Atomic.write([Byte(bitPattern: 1)], to: path)

            if let made = try File.System.Stat.creation(at: path) {
                #expect(made <= (try File.System.Stat.info(at: path)).times.modification)
            }
        }
    }
}

#if os(Linux)
    extension `File.System.Stat Tests`.Test.Unit {
        @Test(.timeLimit(.minutes(1)))
        func `a file has a creation time wherever its file system keeps one`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "made.txt"
                try File.System.Write.Atomic.write([Byte(bitPattern: 1)], to: path)
                let found = try Kernel.File.Statx.get(path: path.view, mask: .birthTime, options: [])
                let made = try File.System.Stat.creation(at: path)
                #expect((made != nil) == found.mask.contains(.birthTime))
                #expect(try File.System.Stat.creation(at: path, links: .unfollowed) == made)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a link to nowhere has a creation time of its own`() throws {
            try File.Directory.temporary { dir in
                let link = dir.path / "link"
                try File.System.Link.Symbolic.create(at: link, pointingTo: "nowhere")
                let found = try Kernel.File.Statx.get(path: link.view, mask: .birthTime, options: .noFollow)
                #expect((try File.System.Stat.creation(at: link, links: .unfollowed) != nil) == found.mask.contains(.birthTime))
            }
        }
    }
#endif

#if !os(Windows)
    extension `File.System.Stat Tests`.Test.Unit {
        @Test(.timeLimit(.minutes(1)))
        func `each kind of file the kernel names is told as it is`() throws {
            let past = try Time.Instant(secondsSinceUnixEpoch: 0, nanosecondFraction: 0)
            let kinds: [(Kernel.File.Stats.Kind, File.System.Metadata.Kind)] = [
                (.regular, .regular), (.directory, .directory), (.link(.symbolic), .symbolicLink), (.device(.block), .blockDevice),
                (.device(.character), .characterDevice), (.fifo, .fifo), (.socket, .socket), (.unknown, .regular),
            ]
            for (kind, expected) in kinds {
                let stats = Kernel.File.Stats(
                    size: 0,
                    type: kind,
                    permissions: .init(rawValue: 0),
                    uid: 0,
                    gid: 0,
                    inode: 0,
                    device: 0,
                    linkCount: 1,
                    accessTime: past,
                    modificationTime: past,
                    changeTime: past
                )
                #expect(File.System.Stat.makeInfo(from: stats).type == expected)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a path is a file, a folder or a link, and a missing one is none of them`() throws {
            try File.Directory.temporary { dir in
                let file = dir.path / "file"
                let link = dir.path / "link"
                try File.System.Write.Atomic.write([Byte](utf8: "text"), to: file)
                try File.System.Link.Symbolic.create(at: link, pointingTo: "file")
                for (path, expected) in [(file, [true, false, false]), (dir.path, [false, true, false]), (link, [true, false, true]), (dir.path / "gone", [false, false, false])] {
                    let stat = File(path).stat
                    #expect([stat.isFile, stat.isDirectory, stat.isSymlink] == expected)
                }
            }
        }
    }
#endif
