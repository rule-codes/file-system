#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        #if os(Windows)
            import Microsoft_Windows_32_Kernel_Directory
        #else
            import Thread_Event
            import Kernel_Event
        #endif
        import Kernel
        #if os(Linux)
            import Linux_Kernel
        #endif
        import Kernel_File

        extension File.Watch {

            internal actor State {
                #if !os(Windows)
                    nonisolated internal let events: Kernel.Event.Actor
                #endif

                nonisolated internal let signal = File.Watch.Signal()

                internal let path: File.Path

                internal let directory: File.Path

                internal let options: Options

                private let existed: Bool

                internal var parent: Watched?

                internal var file: Watched?

                internal var seen: File.System.Metadata.Info?

                private var started = false

                internal var finished = false

                #if os(Linux)
                    internal var instance: File.Watch.Instance?
                #elseif os(Windows)
                    internal var instance: File.Watch.Instance?

                    internal var requests: [UInt: Microsoft.Windows32.Kernel.Directory.Changes.Request] = [:]
                #endif

                internal init(path: File.Path, existed: Bool = false, options: Options) throws(File.Watch.Error) {
                    #if !os(Windows)
                        do throws(Kernel.Event.Failure) {
                            self.events = try Kernel.Event.Actor.shared()
                        } catch {
                            throw .events(error)
                        }
                    #endif
                    self.path = path
                    self.directory = path.parent ?? "."
                    self.options = options
                    self.existed = existed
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
                            parent?.subscription.task.cancel()
                            file?.subscription.task.cancel()
                        #endif
                    }
                #endif
            }
        }

        #if !os(Windows)
            extension File.Watch.State {
                nonisolated internal var unownedExecutor: UnownedSerialExecutor {
                    unsafe events.unownedExecutor
                }
            }
        #endif

        extension File.Watch.State {
            internal func next() async -> Result<File?, File.Watch.Error> {
                do throws(File.Watch.Error) {
                    return .success(try await advance())
                } catch {
                    await finish()
                    return .failure(error)
                }
            }

            nonisolated internal func resume() {
                signal.resume()
            }

            private func advance() async throws(File.Watch.Error) -> File? {
                if !started {
                    started = true
                    guard let watched = try await watch(directory) else { throw .removed(directory) }
                    parent = watched
                    if try await refresh() || existed { return File(path) }
                }
                while true {
                    if Task.isCancelled || finished {
                        await finish()
                        return nil
                    }
                    await signal.wait()
                    guard signal.lower() else { continue }
                    guard try differs() else { continue }
                    if options.latency > .zero {
                        await options.pause(options.latency)
                        guard !Task.isCancelled else { continue }
                        _ = signal.lower()
                    }
                    if try await refresh() { return File(path) }
                }
            }
        }

        extension File.Watch.State {
            private func current() throws(File.Watch.Error) -> File.System.Metadata.Info? {
                let holder: File.System.Metadata.Info
                do throws(Kernel.File.Stats.Error) {
                    holder = try File.System.Stat.info(at: directory)
                } catch {
                    throw .removed(directory)
                }
                guard parent?.node == Self.node(holder) else { throw .removed(directory) }
                do throws(Kernel.File.Stats.Error) {
                    return try File.System.Stat.info(at: path)
                } catch {
                    return nil
                }
            }

            private func differs() throws(File.Watch.Error) -> Bool {
                let info = try current()
                return !Self.same(info, seen) || file?.node != info.map(Self.node)
            }

            private func refresh() async throws(File.Watch.Error) -> Bool {
                let before = try current()
                if file?.node != before.map(Self.node) {
                    let found = try await watch(path)
                    let replaced = file
                    file = found
                    if let replaced {
                        await release([replaced])
                    }
                }
                let now = try current()
                defer { seen = now }
                return !Self.same(now, seen)
            }

            internal static func node(_ info: File.System.Metadata.Info) -> Node {
                Node(inode: info.inode, device: info.device)
            }

            private static func same(_ lhs: File.System.Metadata.Info?, _ rhs: File.System.Metadata.Info?) -> Bool {
                guard let lhs, let rhs else { return lhs == nil && rhs == nil }
                return node(lhs) == node(rhs) && lhs.size == rhs.size && lhs.times.modification == rhs.times.modification
            }

            private func finish() async {
                finished = true
                await release([parent.take(), file.take()].compactMap { $0 })
                #if os(Linux)
                    if let removed = instance.take() {
                        await removed.close()
                    }
                #elseif os(Windows)
                    requests.removeAll()
                    if let removed = instance.take() {
                        await removed.close()
                    }
                #endif
            }
        }

    #endif
#endif
