#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

        import Thread_Event
        import Kernel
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
                        // swift-linter:disable:next isolation assumption
                        // REASON: an isolated deinit runs on this actor's executor, which is the executor of events (unownedExecutor).
                        events.assumeIsolated { $0.deregister(entry.id) }
                    }
                }
            }
        }

        extension File.Directory.Watch.State {
            private struct Watched {
                let id: Kernel.Event.ID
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

            private func receive(_ id: Kernel.Event.ID, _ path: File.Path) async {
                guard watched[path]?.id == id, !finished else { return }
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
                guard try watch(path) else { return }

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

            private func watch(_ path: File.Path) throws(File.Directory.Watch.Error) -> Bool {
                guard !finished else { return false }
                let limit = Int(clamping: options.limit)
                guard watched.count < limit else { throw .limit(limit) }

                let isRoot = path == root
                // swift-linter:disable:next isolation assumption
                // REASON: this actor runs on the executor of events (unownedExecutor), so registering needs no await between the checks above and the write below.
                let registered = events.assumeIsolated { events in
                    Self.register(path, root: isRoot, on: events)
                }
                guard let id = try registered.get() else { return false }
                let task = Task { [weak self, events] in
                    while true {
                        do throws(Kernel.Event.Failure) {
                            try await events.wait(for: id, interest: Self.interest)
                        } catch {
                            return
                        }
                        guard let state = self else { return }
                        await state.receive(id, path)
                    }
                }
                watched[path] = Watched(id: id, task: task)
                queue(path)
                return true
            }

            private static func register(
                _ path: File.Path,
                root: Bool,
                on events: isolated Kernel.Event.Actor
            ) -> Result<Kernel.Event.ID?, File.Directory.Watch.Error> {
                let descriptor: Kernel.Descriptor
                do throws(Kernel.File.Open.Error) {
                    descriptor = try Kernel.File.Open.open(path: path.view, mode: .read, permissions: Kernel.File.Permissions(rawValue: 0), options: [.eventOnly, .execClose, .noFollow])
                } catch {
                    if case .handle(.limit) = error { return .failure(.open(path, error)) }
                    guard root else { return .success(nil) }
                    return .failure(.open(path, error))
                }
                do throws(Kernel.Event.Failure) {
                    return .success(try events.register(descriptor, interest: interest))
                } catch {
                    return .failure(.events(error))
                }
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
                for (candidate, entry) in watched where candidate.hasPrefix(path) {
                    watched[candidate] = nil
                    entry.task.cancel()
                    await events.deregister(entry.id)
                }
                pending.removeAll { $0.hasPrefix(path) }
            }

            private func finish() async {
                finished = true
                let entries = watched.values
                watched.removeAll()
                pending.removeAll()
                for entry in entries {
                    entry.task.cancel()
                    await events.deregister(entry.id)
                }
            }
        }

    #endif
#endif
