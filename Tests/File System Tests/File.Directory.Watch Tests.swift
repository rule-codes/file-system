#if Watch
    #if os(macOS) || os(Linux) || os(Windows)

        import Clock_Concurrency
        import Standard_Library_Extensions_Test_Support
        import Testing

        import Either
        import Kernel
        import Kernel_File
        @testable import File_System
        import File_System_Test_Support
        #if os(Linux)
            import Glibc
            import Thread_Event
        #endif

        extension File.Directory.Watch {
            @Suite(.hang)
            struct Test {
                @Suite struct Unit {}
                @Suite struct `Edge Case` {}
                @Suite struct Integration {}
            }
        }

        extension File.Directory.Watch.State {
            func perform<Value: Sendable>(
                _ body: @Sendable (isolated File.Directory.Watch.State) async throws -> Value
            ) async throws -> Value {
                try await body(self)
            }
        }

        extension File.Directory.Watch.Test {

            static func waiting(
                _ state: File.Directory.Watch.State
            ) async -> Task<Result<File.Directory?, File.Directory.Watch.Error>, any Swift.Error> {
                let (starts, started) = AsyncStream<Void>.makeStream()
                let next = Task {
                    try await state.perform { state in
                        started.yield()
                        return await state.next()
                    }
                }
                var waits = starts.makeAsyncIterator()
                await waits.next()
                _ = await state.finished
                return next
            }

            static func touch(_ path: File.Path) throws(Either<Kernel.File.Open.Error, Kernel.Close.Error>) {
                let handle: File.Handle
                do throws(Kernel.File.Open.Error) {
                    handle = try File.Handle.open(path, mode: .write, options: [.create, .execClose])
                } catch {
                    throw .left(error)
                }
                do throws(Kernel.Close.Error) {
                    try handle.close()
                } catch {
                    throw .right(error)
                }
            }

            static func take(
                _ count: Int,
                from iterator: inout File.Directory.Watch.Iterator
            ) async throws(File.Directory.Watch.Error) -> Set<File.Path> {
                var paths: Set<File.Path> = []
                for _ in 0..<count {
                    guard let directory = try await iterator.next() else { break }
                    paths.insert(directory.path)
                }
                return paths
            }

            struct Node: Hashable {
                let inode: Kernel.Inode
            }

            static func node(_ path: File.Path) throws(Kernel.File.Stats.Error) -> Node {
                Node(inode: try File.System.Stat.info(at: path).inode)
            }

            #if !os(Windows)
                static func descriptors(on nodes: Set<Node>) throws(File.Directory.Contents.Error) -> Int {
                    #if os(Linux)
                        try Inotify.watches(on: nodes.map(\.inode))
                    #else
                        let table: File.Path = "/dev/fd"
                        var count = 0
                        for entry in try File.Directory.Contents.list(at: File.Directory(table)) {
                            guard let path = entry.validPath else { continue }
                            do throws(Kernel.File.Stats.Error) {
                                let info = try File.System.Stat.info(at: path)
                                if info.type == .directory, nodes.contains(Node(inode: info.inode)) { count += 1 }
                            } catch {
                                continue
                            }
                        }
                        return count
                    #endif
                }
            #endif
        }

        extension File.Directory.Watch.Test.Unit {

            @Test
            func `iteration first yields every watched directory and leaves out hidden and descended-against ones`()
                async throws
            {
                try await File.Directory.temporary { dir in
                    let a = dir.path / "a"
                    let b = a / "b"
                    let modules = dir.path / "node_modules"
                    let hidden = dir.path / ".build"
                    let directories: [File.Path] = [a, b, modules, modules / "dependency", hidden]
                    for path in directories {
                        try File.System.Create.Directory.create(at: path)
                    }

                    let watch = dir.watch(
                        options: .init(descend: { Swift.String($0.name) != "node_modules" })
                    )
                    var iterator = watch.makeAsyncIterator()
                    let initial = try await File.Directory.Watch.Test.take(3, from: &iterator)

                    #expect(initial == [dir.path, a, b])
                }
            }

            @Test
            func `a file created in a nested subfolder reports that subfolder`() async throws {
                try await File.Directory.temporary { dir in
                    let nested = dir.path / "a" / "b"
                    try File.System.Create.Directory.create(at: dir.path / "a")
                    try File.System.Create.Directory.create(at: nested)

                    var iterator = dir.watch().makeAsyncIterator()
                    _ = try await File.Directory.Watch.Test.take(3, from: &iterator)

                    try File.Directory.Watch.Test.touch(nested / "document.pdf")

                    let changed = try await iterator.next()
                    #expect(changed?.path == nested)
                }
            }

            @Test
            func `a new subfolder is watched and a file in it is reported`() async throws {
                try await File.Directory.temporary { dir in
                    var iterator = dir.watch().makeAsyncIterator()
                    _ = try await File.Directory.Watch.Test.take(1, from: &iterator)

                    let added = dir.path / "added"
                    try File.System.Create.Directory.create(at: added)

                    let afterAdding = try await File.Directory.Watch.Test.take(2, from: &iterator)
                    #expect(afterAdding == [added, dir.path])

                    try File.Directory.Watch.Test.touch(added / "document.pdf")

                    let changed = try await iterator.next()
                    #expect(changed?.path == added)
                }
            }

            @Test
            func `a removed subfolder is dropped and its parent reported`() async throws {
                try await File.Directory.temporary { dir in
                    let a = dir.path / "a"
                    let b = a / "b"
                    try File.System.Create.Directory.create(at: a)
                    try File.System.Create.Directory.create(at: b)
                    #if !os(Windows)
                        let nodeB = try File.Directory.Watch.Test.node(b)
                    #endif
                    #if os(Linux)
                        let held = unsafe Glibc.open(Swift.String(b), O_RDONLY | O_CLOEXEC)
                        defer { _ = Glibc.close(held) }
                    #endif

                    var iterator = dir.watch().makeAsyncIterator()
                    _ = try await File.Directory.Watch.Test.take(3, from: &iterator)
                    #if !os(Windows)
                        #expect(try File.Directory.Watch.Test.descriptors(on: [nodeB]) == 1)
                    #endif

                    try File.System.Delete.delete(at: b, contents: .deleted)

                    let changed = try await iterator.next()
                    #expect(changed?.path == a)
                    #if !os(Windows)
                        #expect(try File.Directory.Watch.Test.descriptors(on: [nodeB]) == 0)
                    #endif

                    try File.Directory.Watch.Test.touch(a / "document.pdf")
                    let again = try await iterator.next()
                    #expect(again?.path == a)
                }
            }
        }

        extension File.Directory.Watch.Test.`Edge Case` {

            #if !os(Windows)
                @Test
                func `an unreadable subfolder is left out and the watch goes on`() async throws {
                    #if os(Linux)
                        guard geteuid() != 0 else { return }
                    #endif

                    try await File.Directory.temporary { dir in
                        let locked = dir.path / "locked"
                        let open = dir.path / "open"
                        try File.System.Create.Directory.create(at: locked)
                        try File.System.Create.Directory.create(at: locked / "inner")
                        try File.System.Create.Directory.create(at: open)
                        try File.System.Metadata.Permissions.set([], at: locked)
                        defer {
                            try? File.System.Metadata.Permissions.set(
                                [.owner.read, .owner.write, .owner.execute],
                                at: locked
                            )
                        }

                        var iterator = dir.watch().makeAsyncIterator()
                        var seen: Set<File.Path> = []
                        while !seen.isSuperset(of: [dir.path, open]), let next = try await iterator.next() {
                            seen.insert(next.path)
                        }
                        #expect(!seen.contains(locked / "inner"))

                        try File.Directory.Watch.Test.touch(open / "document.pdf")

                        var changed: File.Path?
                        for _ in 0..<2 where changed != open {
                            changed = try await iterator.next()?.path
                        }
                        #expect(changed == open)
                    }
                }
            #endif

            @Test
            func `a subfolder renamed within the tree is watched under its new name`() async throws {
                try await File.Directory.temporary { dir in
                    let a = dir.path / "a"
                    let before = a / "before"
                    let after = a / "after"
                    try File.System.Create.Directory.create(at: a)
                    try File.System.Create.Directory.create(at: before)
                    #if !os(Windows)
                        let node = try File.Directory.Watch.Test.node(before)
                    #endif

                    var iterator = dir.watch().makeAsyncIterator()
                    _ = try await File.Directory.Watch.Test.take(3, from: &iterator)

                    try File.System.Move.move(from: before, to: after)

                    let afterRenaming = try await File.Directory.Watch.Test.take(2, from: &iterator)
                    #expect(afterRenaming == [after, a])
                    #if !os(Windows)
                        #expect(try File.Directory.Watch.Test.descriptors(on: [node]) == 1)
                    #endif

                    try File.Directory.Watch.Test.touch(after / "document.pdf")
                    let changed = try await iterator.next()
                    #expect(changed?.path == after)
                }
            }

            #if !os(Windows)
                @Test
                func `the descriptor limit a watch counts against is readable through Kernel`() throws {
                    let limit = try Kernel.Resource.Limit.get(.descriptors)
                    #expect(limit.current > 0)
                    #expect(limit.current <= limit.maximum)
                }
            #endif

            @Test
            func `passing the limit throws`() async throws {
                try await File.Directory.temporary { dir in
                    try File.System.Create.Directory.create(at: dir.path / "a")

                    var iterator = dir.watch(options: .init(limit: 1)).makeAsyncIterator()
                    await #expect(throws: File.Directory.Watch.Error.limit(1)) {
                        _ = try await iterator.next()
                    }
                }
            }

            @Test
            func `removing the watched directory throws`() async throws {
                try await File.Directory.temporary { dir in
                    let root = dir.path / "root"
                    try File.System.Create.Directory.create(at: root)

                    var iterator = File.Directory(root).watch().makeAsyncIterator()
                    _ = try await File.Directory.Watch.Test.take(1, from: &iterator)

                    try File.System.Delete.delete(at: root, contents: .deleted)

                    await #expect(throws: File.Directory.Watch.Error.removed(root)) {
                        _ = try await iterator.next()
                    }
                }
            }
        }

        #if os(Linux)
            extension File.Directory.Watch.Test.`Edge Case` {

                @Test
                func `a directory made and filled at once below a watched one is reported and watched`() async throws {
                    try await File.Directory.temporary { dir in
                        var iterator = dir.watch().makeAsyncIterator()
                        _ = try await File.Directory.Watch.Test.take(1, from: &iterator)

                        let outer = dir.path / "outer"
                        let inner = outer / "inner"
                        try File.System.Create.Directory.create(at: outer)
                        try File.System.Create.Directory.create(at: inner)
                        try File.Directory.Watch.Test.touch(inner / "document.pdf")

                        var seen: Set<File.Path> = []
                        while !seen.isSuperset(of: [dir.path, outer, inner]), let next = try await iterator.next() {
                            seen.insert(next.path)
                        }
                        let nodes: Set<File.Directory.Watch.Test.Node> = [
                            try File.Directory.Watch.Test.node(outer),
                            try File.Directory.Watch.Test.node(inner),
                        ]
                        #expect(try File.Directory.Watch.Test.descriptors(on: nodes) == 2)
                    }
                }

                @Test
                func `an overflow of the kernel's queue reports every directory again`() async throws {
                    try await File.Directory.temporary { dir in
                        let a = dir.path / "a"
                        try File.System.Create.Directory.create(at: a)

                        let state = try File.Directory.Watch.State(path: dir.path, options: .init())
                        var initial: Set<File.Path> = []
                        for _ in 0..<2 {
                            if let next = try await state.next().get() { initial.insert(next.path) }
                        }
                        #expect(initial == [dir.path, a])

                        let lost = dir.path / "lost"
                        try File.System.Create.Directory.create(at: lost)
                        await state.receive(
                            .success([.init(watch: nil, mask: .overflow, cookie: .init(rawValue: 0), name: [])])
                        )

                        var again: Set<File.Path> = []
                        while !again.isSuperset(of: [dir.path, a, lost]), let next = try await state.next().get() {
                            again.insert(next.path)
                        }
                        #expect(again == [dir.path, a, lost])
                    }
                }

                @Test
                func `the kernel's limit on watches is a typed error`() {
                    let error = Kernel.File.Open.Error(Kernel.File.Inotify.Error.limit)
                    #expect(error == .handle(.limit(.system)))
                }
            }

            extension File.Directory.Watch.Test.Integration {

                @Test
                func `an inotify instance waits through the event source`() async throws {
                    try await File.Directory.temporary { dir in
                        let (batches, deliver) = AsyncStream.makeStream(of: File.Watch.Instance.Batch.self)
                        let inotify = try await File.Watch.Instance.open(on: try Kernel.Event.Actor.shared()) { batch in
                            deliver.yield(batch)
                            return true
                        }
                        let watch = try inotify.add(dir.path, mask: .create)

                        try File.Directory.Watch.Test.touch(dir.path / "document.pdf")

                        var received = batches.makeAsyncIterator()
                        let events = try await received.next()?.get()
                        #expect(events?.map(\.watch) == [watch])
                        #expect(events?.map(\.name) == [Array("document.pdf".utf8)])
                        await inotify.close()
                    }
                }
            }
        #endif

        extension File.Directory.Watch.Test.Integration {

            @Test
            func `a released watch state cancels what waits on its events`() async throws {
                try await File.Directory.temporary { dir in
                    var state: File.Directory.Watch.State? = try File.Directory.Watch.State(
                        path: dir.path,
                        options: .init()
                    )
                    _ = try await state?.next().get()
                    #if os(Linux) || os(Windows)
                        let waits = await [state?.instance?.task].compactMap { $0 }
                    #else
                        let waits = await state?.watched.values.map(\.task) ?? []
                    #endif
                    #expect(waits.count == 1)

                    state = nil
                    for wait in waits { await wait.value }

                    #if !os(Windows)
                        for wait in waits { #expect(wait.isCancelled) }
                    #endif
                }
            }

            @Test
            func `a removed folder is dropped before it is reported`() async throws {
                try await File.Directory.temporary { dir in
                    let a = dir.path / "a"
                    try File.System.Create.Directory.create(at: a)
                    let state = try File.Directory.Watch.State(path: dir.path, options: .init())
                    #expect(try await state.next().get()?.path == dir.path)

                    let (pending, watched) = try await state.perform { state in
                        try File.System.Delete.delete(at: a, contents: .deleted)
                        try await state.rescan(dir.path)
                        return (state.pending, Array(state.watched.keys))
                    }

                    #expect(pending == [dir.path])
                    #expect(watched == [dir.path])
                }
            }

            @Test
            func `cancelling the consuming task closes every descriptor`() async throws {
                try await File.Directory.temporary { dir in
                    let a = dir.path / "a"
                    let b = a / "b"
                    try File.System.Create.Directory.create(at: a)
                    try File.System.Create.Directory.create(at: b)
                    #if !os(Windows)
                        let nodes: Set<File.Directory.Watch.Test.Node> = [
                            try File.Directory.Watch.Test.node(dir.path),
                            try File.Directory.Watch.Test.node(a),
                            try File.Directory.Watch.Test.node(b),
                        ]
                        #expect(try File.Directory.Watch.Test.descriptors(on: nodes) == 0)
                    #endif

                    let watch = dir.watch()
                    let (yields, continuation) = AsyncStream<Void>.makeStream()
                    let task = Task {
                        var yielded = 0
                        for try await _ in watch {
                            yielded += 1
                            continuation.yield()
                        }
                        return yielded
                    }

                    var reports = yields.makeAsyncIterator()
                    for _ in 0..<3 { await reports.next() }
                    #if !os(Windows)
                        #expect(try File.Directory.Watch.Test.descriptors(on: nodes) == 3)
                    #endif

                    task.cancel()
                    let yielded = try await task.value

                    #expect(yielded == 3)
                    #if !os(Windows)
                        #expect(try File.Directory.Watch.Test.descriptors(on: nodes) == 0)
                    #endif
                }
            }

            @Test
            func `a cancelled next closes every descriptor while the iterator lives on`() async throws {
                try await File.Directory.temporary { dir in
                    try File.System.Create.Directory.create(at: dir.path / "a")
                    #if !os(Windows)
                        let nodes: Set<File.Directory.Watch.Test.Node> = [
                            try File.Directory.Watch.Test.node(dir.path),
                            try File.Directory.Watch.Test.node(dir.path / "a"),
                        ]
                    #endif

                    var iterator = dir.watch().makeAsyncIterator()
                    _ = try await File.Directory.Watch.Test.take(2, from: &iterator)
                    #if !os(Windows)
                        #expect(try File.Directory.Watch.Test.descriptors(on: nodes) == 2)
                    #endif

                    let waiting = iterator
                    let task = Task {
                        var iterator = waiting
                        return try await iterator.next()
                    }
                    task.cancel()
                    let last = try await task.value

                    #expect(last == nil)
                    #if !os(Windows)
                        #expect(try File.Directory.Watch.Test.descriptors(on: nodes) == 0)
                    #endif
                    #expect(try await iterator.next() == nil)
                }
            }

            #if !os(Linux)
                @Test
                func `latency reports a burst of changes in a directory once`() async throws {
                    try await File.Directory.temporary { dir in
                        let clock = Clock.Test()
                        let folder = dir.path / "folder"
                        try File.System.Create.Directory.create(at: folder)
                        let state = try File.Directory.Watch.State(path: folder, options: .init(latency: .seconds(1), clock: clock))
                        _ = try await state.next().get()

                        let report = await File.Directory.Watch.Test.waiting(state)
                        try File.Directory.Watch.Test.touch(folder / "first.pdf")
                        try await clock.asleep()
                        try File.Directory.Watch.Test.touch(folder / "second.pdf")
                        await state.signal.wait()
                        await clock.advance(by: .seconds(1))

                        #expect(try await report.value.get()?.path == folder)
                        #expect(await state.pending.isEmpty)
                    }
                }
            #endif
        }

    #endif
#endif
