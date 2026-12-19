#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

        import Thread_Event
        import Kernel
        import Kernel_File
        import Kernel_Event
        import Synchronization

        extension File.Directory.Watch {
            internal actor State {
                nonisolated private let events: Kernel.Event.Actor

                // swift-linter:disable:next lock without reason
                // REASON: resume() runs in a task cancellation handler, which is synchronous and off the actor; it must take the waiting continuation without an await.
                nonisolated private let waiter = Mutex<CheckedContinuation<Void, Never>?>(nil)

                private let root: File.Path

                private let options: Options

                private var watched: [File.Path: Watched] = [:]

                private var pending: [File.Path] = []

                private var failure: File.Directory.Watch.Error?

                private var started = false

                private var finished = false

                internal init(path: File.Path, options: Options) throws(File.Directory.Watch.Error) {
                    do throws(Kernel.Event.Failure) {
                        self.events = try Kernel.Event.Actor.shared()
                    } catch {
                        throw .events(error)
                    }
                    self.root = path
                    self.options = options
                }

                isolated deinit {
                    for entry in watched.values {
                        entry.task.cancel()
                    }
                }
            }
        }

        extension File.Directory.Watch.State {
            private struct Watched {
                let registration: Kernel.Event.Registration
                let task: Task<Void, Never>
            }

            private static let interest: Kernel.Event.Interest = [.change, .rename, .delete, .revoke]

            nonisolated internal var unownedExecutor: UnownedSerialExecutor {
                unsafe events.unownedExecutor
            }
        }

        extension File.Directory.Watch.State {
            internal func next() async -> Result<File.Directory?, File.Directory.Watch.Error> {
                do throws(File.Directory.Watch.Error) {
                    return .success(try await advance())
                } catch {
                    await finish()
                    return .failure(error)
                }
            }

            nonisolated internal func resume() {
                waiter.withLock { $0.take() }?.resume()
            }

            private func advance() async throws(File.Directory.Watch.Error) -> File.Directory? {
                if !started {
                    started = true
                    try await watch(subtree: root)
                }
                while true {
                    if Task.isCancelled || finished {
                        await finish()
                        return nil
                    }
                    if let failure { throw failure }
                    if !pending.isEmpty {
                        return File.Directory(pending.removeFirst())
                    }
                    await changed()
                    guard !pending.isEmpty, options.latency > .zero else { continue }

                    await options.pause(options.latency)
                }
            }

            private func changed() async {
                await withTaskCancellationHandler {
                    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                        waiter.withLock { waiting in
                            if Task.isCancelled {
                                continuation.resume()
                            } else {
                                waiting = continuation
                            }
                        }
                    }
                } onCancel: {
                    resume()
                }
            }

            private func receive(_ registration: Kernel.Event.Registration, _ path: File.Path) async {
                guard watched[path]?.registration === registration, !finished else { return }
                do throws(File.Directory.Watch.Error) {
                    try await rescan(path)
                } catch {
                    failure = if case .list = error, path == root { .removed(root) } else { error }
                }
                resume()
            }
        }

        extension File.Directory.Watch.State {
            private func rescan(_ path: File.Path) async throws(File.Directory.Watch.Error) {
                let entries: [File.Directory.Entry]
                do throws(File.Directory.Contents.Error) {
                    entries = try File.Directory.Contents.list(at: File.Directory(path))
                } catch {
                    guard path != root else { throw .list(path, error) }
                    await drop(path)
                    return
                }

                var present: Set<File.Path> = []
                for entry in entries where entry.type == .directory && admits(entry) {
                    guard let child = entry.validPath else { continue }
                    present.insert(child)
                    if watched[child] == nil {
                        try await watch(subtree: child)
                    }
                }
                for child in watched.keys where child.parent == path && !present.contains(child) {
                    await drop(child)
                }
                queue(path)
            }

            private func watch(subtree path: File.Path) async throws(File.Directory.Watch.Error) {
                guard try await watch(path) else { return }

                let entries: [File.Directory.Entry]
                do throws(File.Directory.Contents.Error) {
                    entries = try File.Directory.Contents.list(at: File.Directory(path))
                } catch {
                    guard path == root else { return }
                    throw .list(path, error)
                }
                for entry in entries where entry.type == .directory && admits(entry) {
                    guard let child = entry.validPath, watched[child] == nil else { continue }
                    try await watch(subtree: child)
                }
            }

            private func watch(_ path: File.Path) async throws(File.Directory.Watch.Error) -> Bool {
                guard !finished else { return false }
                let limit = Int(clamping: options.limit)
                guard watched.count < limit else { throw .limit(limit) }

                let descriptor: Kernel.Descriptor
                do throws(Kernel.File.Open.Error) {
                    descriptor = try Kernel.File.Open.open(path: path.view, mode: .read, permissions: Kernel.File.Permissions(rawValue: 0), options: [.eventOnly, .execClose, .noFollow])
                } catch {
                    if case .handle(.limit) = error { throw .open(path, error) }
                    guard path == root else { return false }
                    throw .open(path, error)
                }

                let registration: Kernel.Event.Registration
                do throws(Kernel.Event.Failure) {
                    registration = try await events.register(descriptor, for: Self.interest)
                } catch {
                    throw .events(error)
                }
                guard !finished, watched[path] == nil, watched.count < limit else {
                    await Kernel.Event.Registration.close(registration)
                    if finished || watched[path] != nil { return false }
                    throw .limit(limit)
                }
                let task = Task { [weak self] in
                    while true {
                        do throws(Kernel.Event.Failure) {
                            try await registration.wait(for: Self.interest)
                        } catch {
                            return
                        }
                        guard let state = self else { return }
                        await state.receive(registration, path)
                    }
                }
                watched[path] = Watched(registration: registration, task: task)
                queue(path)
                return true
            }

            private func admits(_ entry: File.Directory.Entry) -> Bool {
                (options.includeHidden || !entry.name.isHiddenByDotPrefix) && options.descend(entry)
            }

            private func queue(_ path: File.Path) {
                if !pending.contains(path) { pending.append(path) }
            }
        }

        extension File.Directory.Watch.State {
            private func drop(_ path: File.Path) async {
                let paths = watched.keys.filter { $0.hasPrefix(path) }
                pending.removeAll { $0.hasPrefix(path) }
                await close(paths.compactMap { watched.removeValue(forKey: $0) })
            }

            private func finish() async {
                finished = true
                var removed: [File.Path: Watched] = [:]
                swap(&removed, &watched)
                pending.removeAll()
                await close(Array((consume removed).values))
            }

            private func close(_ removed: consuming [Watched]) async {
                let tasks = removed.map(\.task)
                var registrations = removed.map(\.registration)
                _ = consume removed
                for task in tasks { task.cancel() }
                for task in tasks { await task.value }
                while !registrations.isEmpty {
                    await Kernel.Event.Registration.close(registrations.removeLast())
                }
            }
        }

    #endif
#endif
