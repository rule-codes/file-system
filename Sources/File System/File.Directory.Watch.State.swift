#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        #if os(Windows)
            import Microsoft_Windows_32_Kernel_Directory
        #else
            import Thread_Event
            import Kernel_Event
        #endif
        import Kernel
        import Kernel_File

        extension File.Directory.Watch {
            internal actor State {
                #if !os(Windows)
                    nonisolated internal let events: Kernel.Event.Actor
                #endif

                nonisolated internal let signal = File.Watch.Signal()

                internal let root: File.Path

                internal let options: Options

                internal var watched: [File.Path: File.Watch.Subscription] = [:]

                internal var pending: [File.Path] = []

                internal var failure: File.Directory.Watch.Error?

                private var started = false

                internal var finished = false

                #if os(Linux)
                    internal var instance: File.Watch.Instance?

                    internal var paths: [Kernel.File.Inotify.Watch: File.Path] = [:]
                #elseif os(Windows)
                    internal var instance: File.Watch.Instance?

                    internal var requests: [UInt: Microsoft.Windows32.Kernel.Directory.Changes.Request] = [:]
                #endif

                internal init(path: File.Path, options: Options) throws(File.Directory.Watch.Error) {
                    #if !os(Windows)
                        do throws(Kernel.Event.Failure) {
                            self.events = try Kernel.Event.Actor.shared()
                        } catch {
                            throw .events(error)
                        }
                    #endif
                    self.root = path
                    self.options = options
                }

                #if os(Windows)
                    deinit {
                        instance?.stop()
                    }
                #else
                    isolated deinit {
                        #if os(Linux)
                            instance?.task.cancel()
                        #else
                            for entry in watched.values {
                                entry.task.cancel()
                            }
                        #endif
                    }
                #endif
            }
        }

        #if !os(Windows)
            extension File.Directory.Watch.State {
                nonisolated internal var unownedExecutor: UnownedSerialExecutor {
                    unsafe events.unownedExecutor
                }
            }
        #endif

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
                signal.resume()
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
                    await signal.wait()
                    _ = signal.lower()
                    guard !pending.isEmpty, options.latency > .zero else { continue }

                    await options.pause(options.latency)
                }
            }
        }

        extension File.Directory.Watch.State {
            internal func rescan(_ path: File.Path) async throws(File.Directory.Watch.Error) {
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

            internal func watch(subtree path: File.Path) async throws(File.Directory.Watch.Error) {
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

            internal func admits(_ entry: File.Directory.Entry) -> Bool {
                (options.includeHidden || !entry.name.isHiddenByDotPrefix) && options.descend(entry)
            }

            internal func queue(_ path: File.Path) {
                if !pending.contains(path) { pending.append(path) }
            }
        }

        #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

            extension File.Directory.Watch.State {
                private func receive(_ registration: Kernel.Event.Registration, _ path: File.Path) async {
                    guard watched[path]?.registration === registration, !finished else { return }
                    do throws(File.Directory.Watch.Error) {
                        try await rescan(path)
                    } catch {
                        failure = if case .list = error, path == root { .removed(root) } else { error }
                    }
                    signal.raise()
                }

                internal func watch(_ path: File.Path) async throws(File.Directory.Watch.Error) -> Bool {
                    guard !finished else { return false }
                    let limit = Int(clamping: options.limit)
                    guard watched.count < limit else { throw .limit(limit) }

                    let descriptor: Kernel.Descriptor
                    do throws(Kernel.File.Open.Error) {
                        descriptor = try File.Watch.Subscription.descriptor(at: path, options: .noFollow)
                    } catch {
                        if case .handle(.limit) = error { throw .open(path, error) }
                        guard path == root else { return false }
                        throw .open(path, error)
                    }

                    let registration: Kernel.Event.Registration
                    do throws(Kernel.Event.Failure) {
                        registration = try await events.register(descriptor, for: File.Watch.Subscription.interest)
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
                                try await registration.wait(for: File.Watch.Subscription.interest)
                            } catch {
                                return
                            }
                            guard let state = self else { return }
                            await state.receive(registration, path)
                        }
                    }
                    watched[path] = File.Watch.Subscription(registration: registration, task: task)
                    queue(path)
                    return true
                }
            }

            extension File.Directory.Watch.State {
                internal func drop(_ path: File.Path) async {
                    let paths = watched.keys.filter { $0.hasPrefix(path) }
                    pending.removeAll { $0.hasPrefix(path) }
                    await File.Watch.Subscription.close(paths.compactMap { watched.removeValue(forKey: $0) })
                }

                internal func finish() async {
                    finished = true
                    var removed: [File.Path: File.Watch.Subscription] = [:]
                    swap(&removed, &watched)
                    pending.removeAll()
                    await File.Watch.Subscription.close(Array((consume removed).values))
                }
            }

        #endif

    #endif
#endif
