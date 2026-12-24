#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux)

        import Thread_Event
        import Kernel
        import Kernel_File
        import Kernel_Event

        extension File.Directory.Watch {
            internal actor State {
                nonisolated internal let events: Kernel.Event.Actor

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
                #endif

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
                    #if os(Linux)
                        instance?.task.cancel()
                    #else
                        for entry in watched.values {
                            entry.task.cancel()
                        }
                    #endif
                }
            }
        }

        extension File.Directory.Watch.State {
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

    #endif
#endif
