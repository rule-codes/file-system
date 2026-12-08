#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

        import IO_Kernel
        import Kernel
        import Synchronization

        extension File.Directory.Watch {
            /// The running watch: the directories it watches and the directories waiting to be yielded. It
            /// runs on the shared event actor's thread, where each watched directory waits for its next change,
            /// so a watch has no thread of its own.
            internal actor State {
                nonisolated private let events: Kernel.Event.Actor

                /// The consumer waiting for a change, resumed by a directory that changed, a failure, or
                /// cancellation.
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

                deinit {
                    let ids = watched.values.map { entry in
                        entry.task.cancel()
                        return entry.id
                    }
                    guard !ids.isEmpty else { return }
                    Task { [events] in
                        for id in ids { await events.deregister(id) }
                    }
                }
            }
        }

        extension File.Directory.Watch.State {
            /// One watched directory: its registration with the event actor and the task that waits on it.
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
            /// The next directory to rescan, or nil once the task is cancelled.
            internal func next() async -> Result<File.Directory?, File.Directory.Watch.Error> {
                do throws(File.Directory.Watch.Error) {
                    return .success(try await advance())
                } catch {
                    await finish()
                    return .failure(error)
                }
            }

            /// Wakes the consumer, if one waits.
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

                    // A burst of changes in one window is yielded once: the directories keep queueing
                    // while this waits.
                    try? await Task.sleep(for: options.latency)
                }
            }

            /// Suspends until a directory changes, the watch fails, or the task is cancelled.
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

            /// Takes in a change of one directory.
            private func receive(_ id: Kernel.Event.ID, _ path: File.Path) async {
                guard watched[path]?.id == id, !finished else { return }
                do throws(File.Directory.Watch.Error) {
                    try await rescan(path)
                } catch {
                    if case .list = error, path == root {
                        failure = .removed(root)
                    } else {
                        failure = error
                    }
                }
                resume()
            }
        }

        extension File.Directory.Watch.State {
            /// Watches the subdirectories that appeared in a changed directory, drops the ones that
            /// went, and queues the directory itself.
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

            /// Watches a directory and every admitted directory below it. A subdirectory that cannot
            /// be opened or listed is left out, with its subtree; only the root's failures throw.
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

            /// Opens and registers one directory, and queues it. False when a subdirectory cannot be
            /// opened: it vanished, or the process may not read it.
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

                // The event actor keeps a duplicate; this descriptor closes when it goes out of scope.
                let id: Kernel.Event.ID
                do throws(Kernel.Event.Failure) {
                    id = try await events.register(descriptor, interest: Self.interest)
                } catch {
                    throw .events(error)
                }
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

            private func admits(_ entry: File.Directory.Entry) -> Bool {
                (options.includeHidden || !entry.name.isHiddenByDotPrefix) && options.descend(entry)
            }

            private func queue(_ path: File.Path) {
                if !pending.contains(path) { pending.append(path) }
            }
        }

        extension File.Directory.Watch.State {
            /// Stops watching a directory and everything below it, closing their descriptors.
            private func drop(_ path: File.Path) async {
                for (candidate, entry) in watched where candidate.hasPrefix(path) {
                    watched[candidate] = nil
                    entry.task.cancel()
                    await events.deregister(entry.id)
                }
                pending.removeAll { $0.hasPrefix(path) }
            }

            /// Ends the watch: every descriptor is closed and the queue emptied.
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
