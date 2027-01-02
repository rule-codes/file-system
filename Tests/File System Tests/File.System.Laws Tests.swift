#if Interface
    import File_System
    import File_System_Interface
    import Kernel
    import Kernel_File
    import File_System_Test_Support
    import Standard_Library_Extensions_Test_Support
    import Testing

    @Suite
    struct `File.System.Laws Tests` {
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
#endif
