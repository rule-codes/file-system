#if os(Linux)
    import File_System_Test_Support
    import Either
    import ISO_9945_Kernel_Time
    import Kernel
    import Testing
    import Time

    #if canImport(Glibc)
        import Glibc
    #elseif canImport(Musl)
        import Musl
    #endif

    @testable import File_System

    extension File.System.Trash {
        @Suite(.serialized)
        struct Test {
            @Suite(.serialized) struct Unit {}
        }
    }

    extension File.System.Trash.Test.Unit {

        private static func text(at path: File.Path) throws(Either<File.System.Read.Full.Error, Never>) -> Swift.String {
            let bytes = try File.System.Read.Full.read(from: path) { $0.withUnsafeBytes { unsafe $0.map { $0 } } }
            return Swift.String(decoding: bytes, as: UTF8.self)
        }

        @Test(.timeLimit(.minutes(1)))
        func `The record percent-encodes the path, keeps its slashes, and dates it in the zone given`() throws {
            let path = File.Path("/home/someone/Brief van de gemeente.pdf")
            let instant = Time.Instant(secondsSinceUnixEpoch: 1_798_675_200)
            #expect(File.System.Trash.date(instant, in: Time.Zone.Rule { _ in .utc }) == "2026-12-31T00:00:00")
            #expect(File.System.Trash.date(instant, in: Time.Zone.Rule { _ in .seconds(-3_600) }) == "2026-12-30T23:00:00")
            let record = Swift.String(decoding: File.System.Trash.record(path, at: instant).map(\.bitPattern), as: UTF8.self)
            #expect(record.hasPrefix("[Trash Info]\nPath=/home/someone/Brief%20van%20de%20gemeente.pdf\nDeletionDate="))
        }

        @Test(.timeLimit(.minutes(1)))
        func `A file moves into the XDG home trash with its record, and a second of its name is numbered`() throws {
            try File.Directory.temporary { dir in
                let previous = unsafe getenv("XDG_DATA_HOME").map { unsafe Swift.String(cString: $0) }
                unsafe setenv("XDG_DATA_HOME", (dir.path / "data").string, 1)
                defer { if let previous { unsafe setenv("XDG_DATA_HOME", previous, 1) } else { unsafe unsetenv("XDG_DATA_HOME") } }

                let trash = dir.path / "data" / "Trash"
                for text in ["first", "second"] {
                    let bytes = Swift.Array(text.utf8).map(Byte.init(bitPattern:))
                    try File.System.Write.Atomic.write(bytes.span, to: dir.path / "Report.txt")
                    _ = try File.System.Trash.move(dir.path / "Report.txt")
                }
                #expect(!File.System.Stat.exists(at: dir.path / "Report.txt"))
                #expect(try Self.text(at: trash / "files" / "Report.txt") == "first")
                #expect(try Self.text(at: trash / "files" / "Report 2.txt") == "second")
                #expect(try Self.text(at: trash / "info" / "Report 2.txt.trashinfo").contains("Path=\((dir.path / "Report.txt").string)\n"))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `A file whose name holds a line break moves into the trash under that name, and a second is numbered`() throws {
            try File.Directory.temporary { dir in
                let previous = unsafe getenv("XDG_DATA_HOME").map { unsafe Swift.String(cString: $0) }
                unsafe setenv("XDG_DATA_HOME", (dir.path / "data").string, 1)
                defer { if let previous { unsafe setenv("XDG_DATA_HOME", previous, 1) } else { unsafe unsetenv("XDG_DATA_HOME") } }

                let trash = dir.path / "data" / "Trash"
                let path = dir.path / File.Path.Component(unchecked: "a\nb.txt".utf8.span)
                for name in ["a\nb.txt", "a\nb 2.txt"] {
                    try File.System.Write.Atomic.write([Byte]().span, to: path)
                    let placed = try File.System.Trash.move(path)
                    #expect(placed == trash / "files" / File.Path.Component(unchecked: name.utf8.span))
                    #expect(File.System.Stat.exists(at: placed))
                    let record = trash / "info" / File.Path.Component(unchecked: (name + ".trashinfo").utf8.span)
                    #expect(try Self.text(at: record).contains("/a%0Ab.txt\n"))
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Trashing a missing file fails as missing`() throws {
            try File.Directory.temporary { dir in
                #expect(throws: File.System.Trash.Error.missing) {
                    try File.System.Trash.move(dir.path / "missing.txt")
                }
            }
        }

        @Test(
            .timeLimit(.minutes(1)),
            arguments: [
                (-1, "1969-12-31T23:59:59"),
                (0, "1970-01-01T00:00:00"),
                (951_782_400, "2000-02-29T00:00:00"),
                (951_868_800, "2000-03-01T00:00:00"),
                (-62_167_219_200, "0000-01-01T00:00:00"),
            ] as [(Int64, Swift.String)]
        )
        func `A date is right on both sides of 1970, of a leap day and of year zero`(seconds: Int64, expected: Swift.String) {
            #expect(File.System.Trash.date(Time.Instant(secondsSinceUnixEpoch: seconds), in: Time.Zone.Rule { _ in .utc }) == expected)
        }

        @Test(.timeLimit(.minutes(1))) func `The last and the first instant have a date in every zone`() {
            let last = File.System.Trash.date(Time.Instant(secondsSinceUnixEpoch: .max), in: Time.Zone.Rule { _ in .seconds(3_600) })
            let first = File.System.Trash.date(Time.Instant(secondsSinceUnixEpoch: .min), in: Time.Zone.Rule { _ in .seconds(-3_600) })
            #expect(last == "292277026596-12-04T16:30:07")
            #expect(first == "-292277022657-01-27T07:29:52")
        }

        @Test(.timeLimit(.minutes(1))) func `A path that is not absolute cannot be trashed`() {
            #expect(throws: File.System.Trash.Error.unavailable) { try File.System.Trash.move("relative.txt") }
        }

        @Test(.timeLimit(.minutes(1)))
        func `A name taken among the files is numbered, and a trash that cannot be made is forbidden`() async {
            await #expect(processExitsWith: .success) {
                try File.Directory.temporary { dir in
                    let trash = dir.path / "data" / "Trash"
                    let path = dir.path / "Report.txt"
                    unsafe setenv("XDG_DATA_HOME", (dir.path / "data").string, 1)
                    try File.System.Create.Directory.create(at: trash / "files", intermediates: .created)
                    try File(trash / "files" / "Report.txt").write.atomic("taken")
                    try File(path).write.atomic("moved")

                    #expect(try File.System.Trash.move(path) == trash / "files" / "Report 2.txt")
                    #expect(try File(trash / "files" / "Report.txt").read.bytes() == [Byte](utf8: "taken"))
                    #expect(!File.System.Stat.exists(at: trash / "info" / "Report.txt.trashinfo"))

                    unsafe setenv("XDG_DATA_HOME", (trash / "files" / "Report.txt").string, 1)
                    try File(path).write.atomic("kept")
                    #expect(throws: File.System.Trash.Error.forbidden) { try File.System.Trash.move(path) }
                    #expect(File.System.Stat.exists(at: path))
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `A name too long for its record is forbidden, and the file stays where it is`() async {
            await #expect(processExitsWith: .success) {
                try File.Directory.temporary { dir in
                    unsafe setenv("XDG_DATA_HOME", (dir.path / "data").string, 1)
                    let path = dir.path / (try File.Path.Component(Swift.String(repeating: "a", count: 250)))
                    try File(path).write.atomic("kept")
                    #expect(throws: File.System.Trash.Error.forbidden) { try File.System.Trash.move(path) }
                    #expect(File.System.Stat.exists(at: path))
                }
            }
        }
    }
#endif
