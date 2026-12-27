#if Glob
    #if !os(Windows)

        import Testing

        import Glob
        import Kernel
        @testable import File_System
        import File_System_Test_Support

        extension File.Directory.Glob {
            @Suite
            struct Test {
                @Suite struct Unit {}
                @Suite struct `Edge Case` {}
                @Suite struct Integration {}
                @Suite(.serialized) struct Performance {}
            }
        }

        extension File.Directory.Glob.Test.Unit {
            @Test(.timeLimit(.minutes(1)))
            func `Glob namespace is accessible via directory.glob`() throws {
                try File.Directory.temporary { dir in
                    let glob = dir.glob
                    _ = glob
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match simple wildcard pattern`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["*.txt"])

                    #expect(matches.count == 2)
                    #expect(matches.allSatisfy { $0.isFile })

                    let paths = matches.map { Swift.String($0.path) }
                    #expect(paths.contains(where: { $0.hasSuffix("/file1.txt") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/file2.txt") }))
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match question mark wildcard`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["file?.txt"])

                    #expect(matches.count == 2)

                    let paths = matches.map { Swift.String($0.path) }
                    #expect(paths.contains(where: { $0.hasSuffix("/file1.txt") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/file2.txt") }))
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match literal pattern`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["file1.txt"])

                    #expect(matches.count == 1)
                    #expect(matches[0].isFile)
                    #expect(Swift.String(matches[0].path).hasSuffix("/file1.txt"))
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match with path segments`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["src/*.swift"])

                    #expect(matches.count == 3)

                    let paths = matches.map { Swift.String($0.path) }
                    #expect(paths.contains(where: { $0.hasSuffix("/src/main.swift") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/src/test.swift") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/src/util.swift") }))
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match returns empty for no matches`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["*.xyz"])

                    #expect(matches.isEmpty)
                }
            }
        }

        extension File.Directory.Glob.Test.Unit {
            @Test(.timeLimit(.minutes(1)))
            func `Match double star recursive`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["**/*.swift"])

                    #expect(matches.count == 3)

                    let paths = matches.map { Swift.String($0.path) }
                    #expect(paths.contains(where: { $0.hasSuffix("/src/main.swift") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/src/test.swift") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/src/util.swift") }))
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match double star finds all md files`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["**/*.md"])

                    #expect(matches.count == 3)

                    let paths = matches.map { Swift.String($0.path) }
                    #expect(paths.contains(where: { $0.hasSuffix("/file3.md") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/docs/readme.md") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/docs/guide.md") }))
                }
            }
        }

        extension File.Directory.Glob.Test.Unit {
            @Test(.timeLimit(.minutes(1)))
            func `files() returns only files`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let files = try dir.glob.files(include: ["*"])

                    #expect(files.count == 3)

                    for file in files {
                        #expect(!File.System.Stat.isDirectory(at: file.path))
                    }
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `files() recursive finds all swift files`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let files = try dir.glob.files(include: ["**/*.swift"])

                    #expect(files.count == 3)

                    let paths = files.map { Swift.String($0.path) }
                    #expect(paths.contains(where: { $0.hasSuffix("/src/main.swift") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/src/test.swift") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/src/util.swift") }))
                }
            }
        }

        extension File.Directory.Glob.Test.Unit {
            @Test(.timeLimit(.minutes(1)))
            func `directories() returns only directories`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let dirs = try dir.glob.directories(include: ["*"])

                    #expect(dirs.count == 2)

                    let paths = dirs.map { Swift.String($0.path) }
                    #expect(paths.contains(where: { $0.hasSuffix("/src") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/docs") }))
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `directories() recursive finds all subdirectories`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let dirs = try dir.glob.directories(include: ["**/*"])

                    #expect(dirs.count >= 2)

                    let paths = dirs.map { Swift.String($0.path) }
                    #expect(paths.contains(where: { $0.hasSuffix("/src") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/docs") }))
                }
            }
        }

        extension File.Directory.Glob.Test.Unit {
            @Test(.timeLimit(.minutes(1)))
            func `Match.isFile returns true for files`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["file1.txt"])

                    #expect(matches.count == 1)
                    #expect(matches[0].isFile == true)
                    #expect(matches[0].isDirectory == false)
                    #expect(matches[0].file != nil)
                    #expect(matches[0].subdirectory == nil)
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match.isDirectory returns true for directories`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["src"])

                    #expect(matches.count == 1)
                    #expect(matches[0].isFile == false)
                    #expect(matches[0].isDirectory == true)
                    #expect(matches[0].file == nil)
                    #expect(matches[0].subdirectory != nil)
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match.path returns absolute path`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["file1.txt"])

                    #expect(matches.count == 1)
                    let pathString = Swift.String(matches[0].path)
                    #expect(pathString.hasPrefix("/"))
                    #expect(pathString.hasSuffix("/file1.txt"))
                }
            }
        }

        extension File.Directory.Glob.Test.Unit {
            @Test(.timeLimit(.minutes(1)))
            func `Match with exclusion pattern`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(
                        include: ["*.txt"],
                        excluding: ["file1.txt"]
                    )

                    #expect(matches.count == 1)
                    #expect(Swift.String(matches[0].path).hasSuffix("/file2.txt"))
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match with multiple include patterns`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["*.txt", "*.md"])

                    #expect(matches.count == 3)

                    let paths = matches.map { Swift.String($0.path) }
                    #expect(paths.contains(where: { $0.hasSuffix("/file1.txt") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/file2.txt") }))
                    #expect(paths.contains(where: { $0.hasSuffix("/file3.md") }))
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match with multiple exclude patterns`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(
                        include: ["**/*.swift"],
                        excluding: ["**/main.swift", "**/test.swift"]
                    )

                    #expect(matches.count == 1)
                    #expect(Swift.String(matches[0].path).hasSuffix("/src/util.swift"))
                }
            }
        }

        extension File.Directory.Glob.Test.Unit {
            @Test(.timeLimit(.minutes(1)))
            func `Dotfiles explicit policy excludes hidden files`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let options = Glob.Options(dotfiles: .explicit)
                    let matches = try dir.glob(include: ["*.txt"], options: options)

                    #expect(matches.count == 2)
                    let paths = matches.map { Swift.String($0.path) }
                    #expect(!paths.contains(where: { $0.hasSuffix("/.hidden.txt") }))
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Dotfiles always policy includes hidden files`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let options = Glob.Options(dotfiles: .always)
                    let matches = try dir.glob(include: ["*.txt"], options: options)

                    #expect(matches.count == 3)
                    let paths = matches.map { Swift.String($0.path) }
                    #expect(paths.contains(where: { $0.hasSuffix("/.hidden.txt") }))
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Deterministic ordering sorts results`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let options = Glob.Options(ordering: .deterministic)
                    let matches = try dir.glob(include: ["*.txt"], options: options)

                    let paths = matches.map { Swift.String($0.path) }
                    #expect(paths == paths.sorted())
                }
            }
        }

        extension File.Directory.Glob.Test.`Edge Case` {
            @Test(.timeLimit(.minutes(1)))
            func `Match empty pattern`() throws {
                try File.Directory.temporary { dir in
                    let matches = try dir.glob(include: [""])

                    #expect(matches.count == 1)
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match pattern with only star`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["*"])

                    #expect(matches.count >= 4)
                }
            }

            @Test(.timeLimit(.minutes(1)), arguments: ["a\nb.md", "a\u{1}b.md", "a\u{7F}b.md"])
            func `A name with a control character is matched as it is on the disk`(name: Swift.String) throws {
                try File.Directory.temporary { dir in
                    let path = dir.path / File.Path.Component(unchecked: name.utf8.span)
                    try File.System.Write.Atomic.write([Byte]().span, to: path)

                    let matches = try dir.glob(include: ["*.md"])

                    #expect(matches.map(\.path) == [path])
                    #expect(matches.allSatisfy { $0.isFile })
                    #expect(try dir.glob.files(include: ["**/*.md"]) == [File(path)])
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `A folder whose name holds a line break is matched with what is in it`() throws {
                try File.Directory.temporary { dir in
                    let folder = dir.path / File.Path.Component(unchecked: "a\nb".utf8.span)
                    try File.System.Create.Directory.create(at: folder)
                    let path = folder / "main.swift"
                    try File.System.Write.Atomic.write([Byte]().span, to: path)

                    #expect(try dir.glob.directories(include: ["*"]) == [File.Directory(folder)])
                    #expect(try dir.glob.files(include: ["**/*.swift"]) == [File(path)])
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match Equatable conformance`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches1 = try dir.glob(include: ["file1.txt"])
                    let matches2 = try dir.glob(include: ["file1.txt"])

                    #expect(matches1 == matches2)
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `Match Hashable conformance`() throws {
                try File.Directory.temporary { dir in
                    try Test.Glob.Fixture.create(in: dir)

                    let matches = try dir.glob(include: ["*.txt"])
                    let matchSet = Set(matches)

                    #expect(matchSet.count == matches.count)
                }
            }
        }

    #endif
#endif
