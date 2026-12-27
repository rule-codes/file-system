#if Watch
    #if os(macOS) || os(Linux) || os(Windows)

        import Clock_Concurrency
        import Testing

        import Kernel
        import Kernel_File
        @testable import File_System
        import File_System_Test_Support

        @Suite struct `File.Watch Tests` {}

        extension `File.Watch Tests` {

            static func write(_ text: Swift.String, to path: File.Path) throws(File.System.Write.Atomic.Error) {
                try File(path).write.atomic(text)
            }

            static func node(_ path: File.Path) throws(Kernel.File.Stats.Error) -> Kernel.Inode {
                try File.System.Stat.info(at: path).inode
            }

            #if !os(Windows)
                static func descriptors(on nodes: [Kernel.Inode]) throws(File.Directory.Contents.Error) -> Int {
                    #if os(Linux)
                        try Inotify.watches(on: nodes)
                    #else
                        let table: File.Path = "/dev/fd"
                        var count = 0
                        for entry in try File.Directory.Contents.list(at: File.Directory(table)) {
                            guard let path = entry.validPath else { continue }
                            do throws(Kernel.File.Stats.Error) {
                                if nodes.contains(try File.System.Stat.info(at: path).inode) { count += 1 }
                            } catch {
                                continue
                            }
                        }
                        return count
                    #endif
                }
            #endif

            struct Recording: _Concurrency.Clock {
                struct Instant: InstantProtocol {
                    var offset: Swift.Duration

                    func advanced(by duration: Swift.Duration) -> Self { Self(offset: offset + duration) }

                    func duration(to other: Self) -> Swift.Duration { other.offset - offset }

                    static func < (lhs: Self, rhs: Self) -> Bool { lhs.offset < rhs.offset }
                }

                let slept: AsyncStream<Swift.Duration>.Continuation

                var now: Instant { Instant(offset: .zero) }

                var minimumResolution: Swift.Duration { .zero }

                func sleep(until deadline: Instant, tolerance: Swift.Duration?) async throws { slept.yield(deadline.offset) }
            }

            @Test(
                arguments: [
                    (.milliseconds(250), .milliseconds(250)),
                    (.seconds(Int64.max), .seconds(3_155_760_000)),
                    (Swift.Duration(attoseconds: .max), .seconds(3_155_760_000)),
                ] as [(Swift.Duration, Swift.Duration)]
            )
            func `a pause sleeps its latency, and a century where a clock could not hold it`(latency: Swift.Duration, expected: Swift.Duration) async {
                let (sleeps, slept) = AsyncStream<Swift.Duration>.makeStream()
                await File.Watch.pause(on: Recording(slept: slept))(latency)
                slept.finish()
                #expect(await sleeps.reduce(into: []) { $0.append($1) } == [expected])
            }

            @Test
            func `a write into the file is reported`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("before", to: path)
                    let node = try Self.node(path)

                    var iterator = File(path).watch().makeAsyncIterator()
                    #expect(try await iterator.next()?.path == path)

                    try File.System.Write.Append.append([Byte](utf8: "more"), to: path)

                    #expect(try await iterator.next()?.path == path)
                    #expect(try Self.node(path) == node)
                }
            }

            @Test
            func `a rename and a deletion are reported`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("text", to: path)

                    var iterator = File(path).watch().makeAsyncIterator()
                    _ = try await iterator.next()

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
            func `after an atomic write the watch goes on with the new file`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("first", to: path)
                    let old = try Self.node(path)
                    #if os(Linux)
                        let held = try File.Handle.open(path, mode: .read, options: [.execClose])
                        defer { withExtendedLifetime(held) {} }
                    #endif

                    var iterator = File(path).watch().makeAsyncIterator()
                    _ = try await iterator.next()

                    try Self.write("second", to: path)
                    #expect(try await iterator.next()?.path == path)
                    let new = try Self.node(path)
                    #expect(new != old)

                    try File.System.Write.Append.append([Byte](utf8: "more"), to: path)
                    #expect(try await iterator.next()?.path == path)
                    #if !os(Windows)
                        #expect(try Self.descriptors(on: [old]) == 0)
                        #expect(try Self.descriptors(on: [new]) == 1)
                    #endif
                }
            }

            @Test
            func `a file that does not exist yet is reported when it is created`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "later"
                    #if !os(Windows)
                        let parent = try Self.node(dir.path)
                    #endif

                    let watch = File(path).watch()
                    let task = Task {
                        var iterator = watch.makeAsyncIterator()
                        return try await iterator.next()?.path
                    }
                    #if !os(Windows)
                        for _ in 0..<200 {
                            if try Self.descriptors(on: [parent]) > 0 { break }
                            try await Task.sleep(for: .milliseconds(10))
                        }
                    #endif

                    try Self.write("text", to: path)

                    #expect(try await task.value == path)
                }
            }

            @Test
            func `a deletion before the first next is reported`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("text", to: path)
                    let watch = File(path).watch()

                    try File.System.Delete.delete(at: path)

                    var iterator = watch.makeAsyncIterator()
                    #expect(try await iterator.next()?.path == path)
                    #expect(!File.System.Stat.exists(at: path))

                    try Self.write("again", to: path)
                    #expect(try await iterator.next()?.path == path)
                }
            }

            @Test
            func `a rename before the first next is reported`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("text", to: path)
                    let watch = File(path).watch()

                    try File.System.Move.move(from: path, to: dir.path / "moved")

                    var iterator = watch.makeAsyncIterator()
                    #expect(try await iterator.next()?.path == path)
                }
            }

            @Test
            func `a write before the first next is reported`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("before", to: path)
                    let watch = File(path).watch()

                    try File.System.Write.Append.append([Byte](utf8: "more"), to: path)

                    var iterator = watch.makeAsyncIterator()
                    #expect(try await iterator.next()?.path == path)
                }
            }

            @Test
            func `a replacement before the first next is reported and the new file is watched`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("first", to: path)
                    let watch = File(path).watch()

                    try Self.write("second", to: path)

                    var iterator = watch.makeAsyncIterator()
                    #expect(try await iterator.next()?.path == path)

                    try File.System.Write.Append.append([Byte](utf8: "more"), to: path)
                    #expect(try await iterator.next()?.path == path)
                }
            }

            @Test
            func `a creation before the first next is reported`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "later"
                    let watch = File(path).watch()

                    try Self.write("text", to: path)

                    var iterator = watch.makeAsyncIterator()
                    #expect(try await iterator.next()?.path == path)
                }
            }

            @Test
            func `latency gives one element for a burst of writes`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("text", to: path)

                    let clock = Clock.Test()
                    var iterator = File(path).watch(options: .init(latency: .seconds(1), clock: clock)).makeAsyncIterator()
                    _ = try await iterator.next()

                    let waiting = iterator
                    let burst = Task {
                        var iterator = waiting
                        return try await iterator.next()?.path
                    }
                    try File.System.Write.Append.append([Byte](utf8: "more"), to: path)

                    var sleeping = false
                    while !sleeping {
                        try await Task.sleep(for: .milliseconds(10))
                        do throws(Clock.Test.Suspension.Error) {
                            try clock.check()
                        } catch {
                            sleeping = true
                        }
                    }
                    try File.System.Write.Append.append([Byte](utf8: "more"), to: path)
                    try File.System.Write.Append.append([Byte](utf8: "more"), to: path)
                    await clock.advance(by: .seconds(1))
                    #expect(try await burst.value == path)

                    let after = iterator
                    let further = Task {
                        var iterator = after
                        return try await iterator.next()?.path
                    }
                    try await Task.sleep(for: .milliseconds(200))
                    further.cancel()
                    #expect(try await further.value == nil)
                }
            }

            #if os(Linux)
                @Test
                func `an overflow of the kernel's queue reports the file again`() async throws {
                    try await File.Directory.temporary { dir in
                        let path = dir.path / "document"
                        try Self.write("text", to: path)

                        let state = try File.Watch.State(path: path, options: .init())
                        #expect(try await state.next().get()?.path == path)

                        await state.receive(
                            .success([.init(watch: nil, mask: .overflow, cookie: .init(rawValue: 0), name: [])])
                        )
                        #expect(try await state.next().get()?.path == path)
                    }
                }
            #endif

            @Test
            func `a released watch state cancels what waits on its events`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("text", to: path)
                    var state: File.Watch.State? = try File.Watch.State(path: path, options: .init())
                    _ = try await state?.next().get()
                    #if os(Linux) || os(Windows)
                        let waits = await [state?.instance?.task].compactMap { $0 }
                        #expect(waits.count == 1)
                    #else
                        let waits = await [state?.parent?.subscription.task, state?.file?.subscription.task]
                            .compactMap { $0 }
                        #expect(waits.count == 2)
                    #endif

                    state = nil
                    for wait in waits { await wait.value }

                    #if !os(Windows)
                        for wait in waits { #expect(wait.isCancelled) }
                    #endif
                }
            }

            @Test
            func `a sibling of the file is not reported`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("text", to: path)

                    var iterator = File(path).watch().makeAsyncIterator()
                    _ = try await iterator.next()

                    let waiting = iterator
                    let task = Task {
                        var iterator = waiting
                        return try await iterator.next()?.path
                    }
                    try Self.write("other", to: dir.path / "sibling")
                    try await Task.sleep(for: .milliseconds(200))
                    task.cancel()

                    #expect(try await task.value == nil)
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
            func `cancellation ends the sequence and closes every descriptor`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.write("text", to: path)
                    #if !os(Windows)
                        let nodes = [try Self.node(dir.path), try Self.node(path)]
                        #expect(try Self.descriptors(on: nodes) == 0)
                    #endif

                    var iterator = File(path).watch().makeAsyncIterator()
                    _ = try await iterator.next()
                    #if !os(Windows)
                        #expect(try Self.descriptors(on: nodes) == 2)
                    #endif

                    let waiting = iterator
                    let task = Task {
                        var iterator = waiting
                        return try await iterator.next()?.path
                    }
                    task.cancel()

                    #expect(try await task.value == nil)
                    #if !os(Windows)
                        #expect(try Self.descriptors(on: nodes) == 0)
                    #endif
                    #expect(try await iterator.next() == nil)
                }
            }
        }

    #endif
#endif
