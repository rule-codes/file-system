#if Watch
    #if os(Linux) && (arch(x86_64) || arch(arm64))
        #if canImport(Glibc)
            import Glibc
        #elseif canImport(Musl)
            import Musl
        #endif
        import File_System_Test_Support
        import Kernel
        import Kernel_Event
        import Kernel_File
        import Synchronization
        import Testing
        import Thread_Event

        @testable import File_System

        @Suite(.timeLimit(.minutes(1))) struct `File.Watch+Linux Tests` {
            private static let overflow = Kernel.File.Inotify.Event(watch: nil, mask: .overflow, cookie: .init(rawValue: 0), name: [])

            private static func touch(_ path: File.Path) throws {
                try File.System.Write.Append.append([Byte](utf8: "text"), to: path)
            }

            private static func first(_ directory: File.Directory) async -> File.Directory.Watch.Error? {
                await #expect(throws: File.Directory.Watch.Error.self) {
                    var iterator = directory.watch().makeAsyncIterator()
                    while try await iterator.next() != nil {}
                }
            }

            private static func first(_ file: File) async -> File.Watch.Error? {
                await #expect(throws: File.Watch.Error.self) {
                    var iterator = file.watch().makeAsyncIterator()
                    while try await iterator.next() != nil {}
                }
            }

            @Test
            func `a watch in a missing directory throws`() async throws {
                try await File.Directory.temporary { dir in
                    let missing = dir.path / "missing"
                    #expect(await Self.first(File.Directory(missing)) == .open(missing, .path(.notFound)))
                    #expect(await Self.first(File(missing / "document")) == .removed(missing))
                }
            }

            @Test
            func `a file named without a directory is watched in the working directory`() async throws {
                #expect(try await File.Watch.State(path: "document", options: .init()).directory == ".")
            }

            @Test
            func `a directory that moves with its parent is removed`() async throws {
                try await File.Directory.temporary { dir in
                    let root = dir.path / "holder" / "root"
                    try File.System.Create.Directory.create(at: root, intermediates: .created)
                    var directory = File.Directory(root).watch().makeAsyncIterator()
                    _ = try await directory.next()
                    try File.System.Move.move(from: dir.path / "holder", to: dir.path / "moved")
                    try Self.touch(dir.path / "moved" / "root" / "document")
                    await #expect(throws: File.Directory.Watch.Error.removed(root)) { try await directory.next() }
                }
            }

            @Test
            func `a file whose directory is renamed is removed`() async throws {
                try await File.Directory.temporary { dir in
                    let holder = dir.path / "holder"
                    try File.System.Create.Directory.create(at: holder)
                    try Self.touch(holder / "document")
                    var file = File(holder / "document").watch().makeAsyncIterator()
                    _ = try await file.next()
                    try File.System.Move.move(from: holder, to: dir.path / "moved")
                    await #expect(throws: File.Watch.Error.removed(holder)) { try await file.next() }
                }
            }

            @Test
            func `a new subfolder past the limit throws`() async throws {
                try await File.Directory.temporary { dir in
                    var iterator = dir.watch(options: .init(limit: .one)).makeAsyncIterator()
                    _ = try await iterator.next()
                    try File.System.Create.Directory.create(at: dir.path / "a")
                    await #expect(throws: File.Directory.Watch.Error.limit(1)) { try await iterator.next() }
                }
            }

            @Test
            func `after an overflow the tree is read again, and what fails there is thrown`() async throws {
                try await File.Directory.temporary { dir in
                    let root = dir.path / "holder" / "root"
                    try File.System.Create.Directory.create(at: root / "child", intermediates: .created)

                    let admits = Admits()
                    let options = File.Directory.Watch.Options(limit: .one, descend: { _ in admits.value.load(ordering: .relaxed) })
                    let limited = try File.Directory.Watch.State(path: root, options: options)
                    #expect(try await limited.next().get()?.path == root)
                    admits.value.store(true, ordering: .relaxed)
                    await limited.receive(.success([Self.overflow]))
                    #expect(await limited.next() == .failure(.limit(1)))

                    let moved = try File.Directory.Watch.State(path: root, options: .init(descend: { _ in false }))
                    #expect(try await moved.next().get()?.path == root)
                    try File.System.Move.move(from: dir.path / "holder", to: dir.path / "moved")
                    await moved.receive(.success([Self.overflow]))
                    #expect(await moved.next() == .failure(.removed(root)))
                }
            }

            private final class Admits: Sendable {
                let value = Atomic(false)
            }

            @Test
            func `a subfolder whose name is no text is left out`() async throws {
                try await File.Directory.temporary { dir in
                    let name = Swift.String(dir.path).utf8.map { CChar(bitPattern: $0) } + [0x2F, -1, 0]
                    #expect(unsafe mkdir(name, 0o700) == 0)
                    var iterator = dir.watch().makeAsyncIterator()
                    #expect(try await iterator.next()?.path == dir.path)
                    try Self.touch(dir.path / "document")
                    #expect(try await iterator.next()?.path == dir.path)
                }
            }

            @Test
            func `a subfolder that is gone before it is read is left out`() async throws {
                try await File.Directory.temporary { dir in
                    let a = dir.path / "a"
                    try File.System.Create.Directory.create(at: a)
                    let state = try File.Directory.Watch.State(path: dir.path, options: .init())
                    _ = try await state.next().get()
                    try await state.watch(subtree: dir.path / "missing")
                    #expect(await Set(state.watched.keys) == [dir.path, a])
                    try File.System.Move.move(from: a, to: dir.path / "b")
                    try await state.rescan(a)
                    #expect(await state.watched[a] == nil)
                    #expect(await state.pending.contains(a) == false)
                    try File.System.Delete.delete(at: dir.path, contents: .deleted)
                    await #expect(throws: File.Directory.Watch.Error.list(dir.path, .pathNotFound(dir.path))) {
                        try await state.rescan(dir.path)
                    }
                }
            }

            @Test
            func `events that arrive after the end watch nothing again`() async throws {
                try await File.Directory.temporary { dir in
                    try Self.touch(dir.path / "document")
                    let directory = try File.Directory.Watch.State(path: dir.path, options: .init())
                    let file = try File.Watch.State(path: dir.path / "document", options: .init())
                    _ = try await directory.next().get()
                    _ = try await file.next().get()
                    let ended = Task {
                        unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
                        return (await directory.next(), await file.next())
                    }
                    #expect(await ended.value.0 == .success(nil))
                    #expect(await ended.value.1 == .success(nil))

                    await directory.receive(.success([Self.overflow]))
                    await file.receive(.success([Self.overflow]))
                    #expect(await directory.next() == .success(nil))
                    #expect(await file.next() == .success(nil))
                    #expect(await directory.instance == nil)
                    #expect(await file.instance == nil)
                }
            }

            @Test
            func `a link to its own directory gives way to a file that is watched`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try File.System.Link.Symbolic.create(at: path, pointingTo: dir.path)
                    let state = try File.Watch.State(path: path, options: .init())
                    _ = try await state.next().get()
                    try Self.touch(dir.path / "new")
                    #expect(unsafe rename(Swift.String(dir.path / "new"), Swift.String(path)) == 0)
                    while await state.file?.node == state.parent?.node { _ = try await state.next().get() }
                    try File.System.Delete.delete(at: path)
                    while await state.file != nil { _ = try await state.next().get() }
                    try Self.touch(path)
                    #expect(try await state.next().get()?.path == path)
                }
            }

            @Test
            func `a cancellation during the latency ends the watch`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    try Self.touch(path)
                    let (sleeps, slept) = AsyncStream<Void>.makeStream()
                    var pauses = sleeps.makeAsyncIterator()
                    let (starts, started) = AsyncStream<Void>.makeStream()
                    var waits = starts.makeAsyncIterator()

                    let file = try File.Watch.State(path: path, options: .init(latency: .seconds(1), clock: Endless(slept: slept)))
                    _ = try await file.next().get()
                    let changed = Task {
                        try await file.perform { state in
                            started.yield()
                            return await state.next()
                        }
                    }
                    await waits.next()
                    try Self.touch(path)
                    await pauses.next()
                    changed.cancel()
                    #expect(try await changed.value == .success(nil))

                    let directory = try File.Directory.Watch.State(path: dir.path, options: .init(latency: .seconds(1), clock: Endless(slept: slept)))
                    _ = try await directory.next().get()
                    let added = Task {
                        try await directory.perform { state in
                            started.yield()
                            return await state.next()
                        }
                    }
                    await waits.next()
                    try Self.touch(dir.path / "other")
                    await pauses.next()
                    added.cancel()
                    #expect(try await added.value == .success(nil))
                }
            }

            @Test
            func `changes during the latency are held back, and each folder stands there once`() async throws {
                try await File.Directory.temporary { dir in
                    let (sleeps, slept) = AsyncStream<Void>.makeStream()
                    let folder = dir.path / "folder"
                    let state = try File.Directory.Watch.State(path: dir.path, options: .init(latency: .seconds(1), clock: Endless(slept: slept)))
                    _ = try await state.next().get()
                    let burst = Task { try await state.next().get()?.path }
                    try Self.touch(dir.path / "first")
                    var pauses = sleeps.makeAsyncIterator()
                    await pauses.next()
                    try Self.touch(dir.path / "second")
                    try File.System.Create.Directory.create(at: folder)
                    while await state.pending.count < 2 { try await Task.sleep(for: .milliseconds(1)) }
                    #expect(await state.pending == [dir.path, folder])
                    burst.cancel()
                    #expect(try await burst.value == nil)
                }
            }

            @Test
            func `a change that is undone within the latency is not reported`() async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    let away = dir.path / "away"
                    try Self.touch(path)
                    let (sleeps, slept) = AsyncStream<Void>.makeStream()
                    let clock = Acting {
                        if File.System.Stat.exists(at: away) { try File.System.Move.move(from: away, to: path) }
                        slept.yield()
                    }
                    let state = try File.Watch.State(path: path, options: .init(latency: .seconds(1), clock: clock))
                    _ = try await state.next().get()
                    let size = try File.System.Stat.info(at: path).size
                    let changed = Task {
                        _ = await state.next()
                        return try File.System.Stat.info(at: path).size
                    }
                    try File.System.Move.move(from: path, to: away)
                    var pauses = sleeps.makeAsyncIterator()
                    await pauses.next()
                    try Self.touch(path)
                    #expect(try await changed.value > size)
                }
            }

            @Test
            func `a subfolder that moves is watched at its new place, whichever place is read first`() async throws {
                try await File.Directory.temporary { dir in
                    let (from, to) = (dir.path / "from", dir.path / "to")
                    try File.System.Create.Directory.create(at: from / "a", intermediates: .created)
                    try File.System.Create.Directory.create(at: to)
                    let state = try File.Directory.Watch.State(path: dir.path, options: .init())
                    _ = try await state.next().get()
                    let node = try File.System.Stat.info(at: from / "a").inode
                    let watched = try await state.perform { state in
                        try File.System.Move.move(from: from / "a", to: to / "a")
                        try await state.rescan(to)
                        try await state.rescan(from)
                        #expect(try Inotify.watches(on: [node]) == 1)
                        return Set(state.watched.keys)
                    }
                    #expect(watched == [dir.path, from, to, to / "a"])
                }
            }

            @Test
            func `a rename in a tree at its limit stays within it`() async throws {
                try await File.Directory.temporary { dir in
                    try File.System.Create.Directory.create(at: dir.path / "a")
                    var iterator = dir.watch(options: .init(limit: 2)).makeAsyncIterator()
                    for _ in 0..<2 { _ = try await iterator.next() }
                    try File.System.Move.move(from: dir.path / "a", to: dir.path / "b")
                    var reported: Set<File.Path> = []
                    while !reported.isSuperset(of: [dir.path, dir.path / "b"]), let next = try await iterator.next() {
                        reported.insert(next.path)
                    }
                    #expect(reported == [dir.path, dir.path / "b"])
                }
            }

            @Test
            func `a deleted subfolder does not end the watch`() async throws {
                try await File.Directory.temporary { dir in
                    let a = dir.path / "a"
                    try File.System.Create.Directory.create(at: a)
                    var iterator = dir.watch().makeAsyncIterator()
                    for _ in 0..<2 { _ = try await iterator.next() }
                    try File.System.Delete.delete(at: a)
                    #expect(try await iterator.next()?.path == dir.path)
                    try Self.touch(dir.path / "document")
                    #expect(try await iterator.next()?.path == dir.path)
                }
            }

            @Test
            func `a watch that failed is over and holds nothing`() async throws {
                try await File.Directory.temporary { dir in
                    let holder = dir.path / "holder"
                    try File.System.Create.Directory.create(at: holder / "a", intermediates: .created)
                    let node = try File.System.Stat.info(at: holder).inode

                    var directory = File.Directory(holder).watch(options: .init(limit: .one)).makeAsyncIterator()
                    await #expect(throws: File.Directory.Watch.Error.limit(1)) { try await directory.next() }
                    #expect(try await directory.next() == nil)

                    var file = File(holder / "document").watch().makeAsyncIterator()
                    try Self.touch(holder / "document")
                    _ = try await file.next()
                    try File.System.Move.move(from: holder, to: dir.path / "moved")
                    await #expect(throws: File.Watch.Error.removed(holder)) { while try await file.next() != nil {} }
                    #expect(try await file.next() == nil)
                    #expect(try Inotify.watches(on: [node]) == 0)
                }
            }

            @Test
            func `a cancelled watch has let go of the kernel's events when it returns`() async throws {
                try await File.Directory.temporary { dir in
                    try Self.touch(dir.path / "document")
                    let nodes = [try File.System.Stat.info(at: dir.path).inode]
                    let directory = try File.Directory.Watch.State(path: dir.path, options: .init())
                    let file = try File.Watch.State(path: dir.path / "document", options: .init())
                    _ = try await directory.next().get()
                    _ = try await file.next().get()
                    #expect(try Inotify.watches(on: nodes) == 2)
                    let ended = Task {
                        unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
                        let first = try await directory.perform { state in
                            _ = await state.next()
                            return try Inotify.watches(on: nodes)
                        }
                        let second = try await file.perform { state in
                            _ = await state.next()
                            return try Inotify.watches(on: nodes)
                        }
                        return [first, second]
                    }
                    #expect(try await ended.value == [1, 0])
                }
            }

            @Test(arguments: [false, true])
            func `a file the kernel stopped watching is watched again`(isLost: Bool) async throws {
                try await File.Directory.temporary { dir in
                    let path = dir.path / "document"
                    let link = dir.path / "elsewhere" / "document"
                    try File.System.Create.Directory.create(at: dir.path / "elsewhere")
                    try Self.touch(path)
                    try File.System.Link.Hard.create(at: link, to: path)
                    let node = try File.System.Stat.info(at: path).inode
                    let state = try File.Watch.State(path: path, options: .init())
                    _ = try await state.next().get()

                    try await state.perform { state in
                        guard let events = state.instance, let file = state.file else {
                            Issue.record("The file is not watched")
                            return
                        }
                        events.remove(file.subscription.watch)
                        guard isLost else { return }
                        do throws(Kernel.File.Inotify.Error) {
                            _ = try Kernel.File.Inotify.read(from: events.registration.descriptor)
                        } catch {
                            #expect(error == .wouldBlock)
                        }
                        await state.receive(.success([Self.overflow]))
                        let reported = try await state.next().get()?.path
                        #expect(reported == path)
                    }
                    let written = Task { try await state.next().get()?.path }
                    while try Inotify.watches(on: [node]) == 0 { try await Task.sleep(for: .milliseconds(10)) }
                    try Self.touch(link)
                    #expect(try await written.value == path)
                }
            }

            private struct Acting: _Concurrency.Clock {
                let act: @Sendable () throws -> Void
                var now: `File.Watch Tests`.Recording.Instant { .init(offset: .zero) }
                var minimumResolution: Swift.Duration { .zero }

                func sleep(until deadline: `File.Watch Tests`.Recording.Instant, tolerance: Swift.Duration?) async throws { try act() }
            }

            private struct Endless: _Concurrency.Clock {
                let slept: AsyncStream<Void>.Continuation
                let never = AsyncStream<Never>.makeStream()
                var now: `File.Watch Tests`.Recording.Instant { .init(offset: .zero) }
                var minimumResolution: Swift.Duration { .zero }

                func sleep(until deadline: `File.Watch Tests`.Recording.Instant, tolerance: Swift.Duration?) async throws {
                    slept.yield()
                    for await _ in never.stream {}
                    throw CancellationError()
                }
            }
        }

        extension File.Watch.State {
            fileprivate func perform<Value: Sendable>(
                _ body: @Sendable (isolated File.Watch.State) async throws -> Value
            ) async throws -> Value {
                try await body(self)
            }
        }

        extension `File.Watch+Linux Tests` {
            @Test
            func `the kernel's limit on watches is thrown`() async {
                await #expect(processExitsWith: .success) {
                    #expect(try Kernel.Fault.watch.error(.ENOSPC) { _ = try Kernel.Event.Actor.shared() } == nil)
                    try await File.Directory.temporary { dir in
                        #expect(await Self.first(dir) == .open(dir.path, .handle(.limit(.system))))
                        #expect(await Self.first(File(dir.path / "document")) == .open(dir.path, .handle(.limit(.system))))
                    }
                }
            }

            @Test
            func `a directory that goes just before the kernel watches it is removed`() async {
                await #expect(processExitsWith: .success) {
                    #expect(try Kernel.Fault.watch.error(.ENOENT) { _ = try Kernel.Event.Actor.shared() } == nil)
                    try await File.Directory.temporary { dir in
                        #expect(await Self.first(File(dir.path / "document")) == .removed(dir.path))
                    }
                }
            }

            @Test
            func `a directory that cannot be listed throws, and a subfolder that cannot be listed stays watched`() async {
                await #expect(processExitsWith: .success) {
                    #expect(try Kernel.Fault.open.error(.EACCES) { _ = try Kernel.Event.Actor.shared() } == nil)
                    try await File.Directory.temporary { dir in
                        #expect(await Self.first(dir) == .list(dir.path, .permissionDenied(dir.path)))

                        let a = dir.path / "a"
                        try File.System.Create.Directory.create(at: a)
                        let state = try File.Directory.Watch.State(path: dir.path, options: .init())
                        try await state.watch(subtree: a)
                        #expect(await Array(state.watched.keys) == [a])
                    }
                }
            }

            @Test
            func `events that cannot be read end the watch`() async {
                await #expect(processExitsWith: .success) {
                    #expect(try Kernel.Fault.events.error(.EIO, onEveryThread: true) {} == nil)
                    try await File.Directory.temporary { dir in
                        #expect(await Self.first(dir) == .open(dir.path, .platform(.init(code: .EIO))))
                        #expect(await Self.first(File(dir.path / "document")) == .removed(dir.path))
                    }
                }
            }

            @Test
            func `a process without a free descriptor cannot watch`() async {
                await #expect(processExitsWith: .success) {
                    try await File.Directory.temporary { dir in
                        let error = try Kernel.Fault.notify.error(.EMFILE, onEveryThread: true) {}
                        #expect(error == nil)
                        let directory = await Self.first(dir)
                        let file = await Self.first(File(dir.path / "document"))
                        #expect(directory == .open(dir.path, .handle(.limit(.process))))
                        #expect(file == .open(dir.path, .handle(.limit(.process))))
                    }
                }
            }

            @Test
            func `a process whose event source cannot start cannot watch`() async {
                await #expect(processExitsWith: .success) {
                    #expect(try Kernel.Fault.poll.error(.EMFILE) { _ = try Kernel.Event.Actor.shared() } != nil)
                    try await File.Directory.temporary { dir in
                        guard case .events = await Self.first(dir), case .events = await Self.first(File(dir.path / "document")) else {
                            Issue.record("The watch started")
                            return
                        }
                    }
                }
            }

            @Test
            func `a watch after the event source ended throws`() async {
                await #expect(processExitsWith: .success) {
                    try await Kernel.Event.Actor.shared().shutdown()
                    try await File.Directory.temporary { dir in
                        #expect(await Self.first(dir) == .events(.left(.shutdown)))
                        #expect(await Self.first(File(dir.path / "document")) == .events(.left(.shutdown)))
                    }
                }
            }
        }
    #endif
#endif
