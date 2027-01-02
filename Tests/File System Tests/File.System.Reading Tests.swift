#if Interface
    import File_System
    import File_System_Interface
    import Kernel
    import Kernel_File
    import File_System_Test_Support
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension File.System.Reading {
        @Suite
        struct Test {
            @Test(.hang)
            func `Reading and writing answered by the file system give what the file system holds`() throws {
                let reading = File.System.Reading.system
                let writing = File.System.Writing.system
                let content = Array("held".utf8).map(Byte.init(bitPattern:))
                try File.Directory.temporary { directory in
                    let first = directory.path / "first.bin"
                    let second = directory.path / "second.bin"
                    let third = directory.path / "third.bin"
                    #expect(!reading.exists(at: first))

                    try writing.write(content, to: first, intermediates: .required, options: .init())
                    #expect(reading.exists(at: first))
                    #expect(try reading.bytes(at: first) == content)
                    #expect(try reading.info(at: first, links: .followed).size == 4)

                    try writing.copy(from: first, to: second, options: .init())
                    try writing.move(from: second, to: third, options: .init())
                    #expect(!reading.exists(at: second))
                    #expect(try reading.bytes(at: third) == content)
                    #expect(try reading.list(at: directory).count == 2)

                    try writing.delete(at: first, contents: .kept)
                    #expect(!reading.exists(at: first))
                }
            }

            @Test(.hang)
            func `Reading answered by a value touches no file`() throws {
                let known: File.Path = "/nowhere/known"
                let held = Array("made".utf8).map(Byte.init(bitPattern:))
                let reading = File.System.Reading(
                    exists: { input in input.path == known },
                    info: { input throws(Kernel.File.Stats.Error) in try File.System.Stat.info(at: input.path, links: input.links) },
                    bytes: { _ throws(File.System.Read.Full.Error) in held },
                    list: { _ throws(File.Directory.Contents.Error) in [] }
                )
                #expect(reading.exists(at: known))
                #expect(!reading.exists(at: "/nowhere/absent"))
                #expect(try reading.bytes(at: known) == held)
            }

            @Test(.hang)
            func `the file system keeps the laws of reading and writing`() throws {
                let reading = File.System.Reading.system
                let writing = File.System.Writing.system
                let content = Array("held".utf8).map(Byte.init(bitPattern:))
                try File.Directory.temporary { directory in
                    let first = directory.path / "first.bin"
                    let second = directory.path / "second.bin"
                    let third = directory.path / "third.bin"
                    #expect(File.System.Reading.Laws.agrees(reading, at: first))

                    #expect(File.System.Writing.Laws.writes(writing, observed: reading, content, to: first))
                    #expect(File.System.Reading.Laws.agrees(reading, at: first))
                    #expect(File.System.Reading.Laws.sized(reading, at: first))
                    #expect(File.System.Writing.Laws.copies(writing, observed: reading, from: first, to: second))
                    #expect(File.System.Writing.Laws.moves(writing, observed: reading, from: second, to: third))
                    #expect(File.System.Reading.Laws.listed(reading, in: directory))
                    #expect(File.System.Writing.Laws.deletes(writing, observed: reading, at: third))
                }
            }

            @Test(.hang)
            func `a reading that says yes to a missing file breaks agreement`() {
                let reading = File.System.Reading(
                    exists: { _ in true },
                    info: { input throws(Kernel.File.Stats.Error) in try File.System.Stat.info(at: input.path, links: input.links) },
                    bytes: { _ throws(File.System.Read.Full.Error) in [] },
                    list: { _ throws(File.Directory.Contents.Error) in [] }
                )
                #expect(!File.System.Reading.Laws.agrees(reading, at: "/nowhere/absent"))
            }
        }
    }
#endif
