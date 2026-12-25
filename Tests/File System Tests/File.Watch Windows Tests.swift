#if Watch
    #if os(Windows)

        import Testing

        import Kernel
        import Kernel_File
        import Microsoft_Windows_32_Kernel_Directory
        @testable import File_System
        import File_System_Test_Support

        @Suite struct `File.Watch Windows Tests` {}

        extension `File.Watch Windows Tests` {

            static func write(_ text: Swift.String, to path: File.Path) throws(File.System.Write.Atomic.Error) {
                try File(path).write.atomic(text)
            }

            @Test
            func `a write, a rename, a deletion and an atomic replacement are reported`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("first", to: path)

                    var iterator = File(path).watch().makeAsyncIterator()
                    #expect(try await iterator.next()?.path == path)

                    try File.System.Write.Append.append([Byte](utf8: "more"), to: path)
                    #expect(try await iterator.next()?.path == path)

                    try Self.write("second", to: path)
                    #expect(try await iterator.next()?.path == path)

                    try File.System.Move.move(from: path, to: dir.path / "moved")
                    #expect(try await iterator.next()?.path == path)

                    try File.System.Move.move(from: dir.path / "moved", to: path)
                    #expect(try await iterator.next()?.path == path)

                    try File.System.Delete.delete(at: path)
                    #expect(try await iterator.next()?.path == path)
                    #expect(!File.System.Stat.exists(at: path))
                }
            }

            @Test
            func `a file that does not exist yet is reported when it is created`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "later"
                    let state = try File.Watch.State(path: path, options: .init())
                    let task = Task { try await state.next().get()?.path }

                    try Self.write("text", to: path)

                    #expect(try await task.value == path)
                }
            }

            @Test
            func `removing the directory of the file throws`() async throws {
                try await File.Directory.temporary { dir in
                    let holder = dir.path / "holder"
                    try File.System.Create.Directory.create(at: holder)
                    let path = holder / "document"
                    try Self.write("text", to: path)

                    var iterator = File(path).watch().makeAsyncIterator()
                    _ = try await iterator.next()

                    try File.System.Delete.delete(at: holder, contents: .deleted)

                    await #expect(throws: File.Watch.Error.removed(holder)) {
                        while try await iterator.next() != nil {}
                    }
                }
            }

            @Test
            func `the directory watch reports the subfolder a file was created in`() async throws {
                try await File.Directory.temporary { dir in
                    let a = dir.path / "a"
                    let nested = a / "b"
                    try File.System.Create.Directory.create(at: a)
                    try File.System.Create.Directory.create(at: nested)

                    var iterator = dir.watch().makeAsyncIterator()
                    var initial: Set<File.Path> = []
                    for _ in 0..<3 {
                        if let next = try await iterator.next() { initial.insert(next.path) }
                    }
                    #expect(initial == [dir.path, a, nested])

                    try Self.write("text", to: nested / "document")

                    #expect(try await iterator.next()?.path == nested)
                }
            }

            @Test
            func `an overflow reports every directory again`() async throws {
                try await File.Directory.temporary { dir in
                    let a = dir.path / "a"
                    try File.System.Create.Directory.create(at: a)

                    let state = try File.Directory.Watch.State(path: dir.path, options: .init())
                    var initial: Set<File.Path> = []
                    for _ in 0..<2 {
                        if let next = try await state.next().get() { initial.insert(next.path) }
                    }
                    #expect(initial == [dir.path, a])

                    await state.take(.overflow)

                    var again: Set<File.Path> = []
                    for _ in 0..<2 {
                        if let next = try await state.next().get() { again.insert(next.path) }
                    }
                    #expect(again == [dir.path, a])
                }
            }
        }

    #endif
#endif
