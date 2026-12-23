#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

        import Thread_Event
        import Kernel
        import Kernel_File
        import Kernel_Event

        extension File.Watch {

            internal actor State {
                nonisolated private let events: Kernel.Event.Actor

                nonisolated private let signal = File.Watch.Signal()

                private let path: File.Path

                private let directory: File.Path

                private let options: Options

                private var parent: Watched?

                private var file: Watched?

                private var seen: File.System.Metadata.Info?

                private var started = false

                private var finished = false

                internal init(path: File.Path, options: Options) throws(File.Watch.Error) {
                    do throws(Kernel.Event.Failure) {
                        self.events = try Kernel.Event.Actor.shared()
                    } catch {
                        throw .events(error)
                    }
                    self.path = path
                    self.directory = path.parent ?? "."
                    self.options = options
                }

                isolated deinit {
                    parent?.subscription.task.cancel()
                    file?.subscription.task.cancel()
                }
            }
        }

        extension File.Watch.State {
            private struct Node: Equatable {
                let inode: Kernel.Inode
                let device: Kernel.Device
            }

            private struct Watched {
                let subscription: File.Watch.Subscription
                let node: Node
            }

            private static let interest = File.Watch.Subscription.interest.union(.attributes)

            nonisolated internal var unownedExecutor: UnownedSerialExecutor {
                unsafe events.unownedExecutor
            }
        }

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
                    if try await refresh() { return File(path) }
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
                        await File.Watch.Subscription.close([replaced.subscription])
                    }
                }
                let now = try current()
                defer { seen = now }
                return !Self.same(now, seen)
            }

            private static func node(_ info: File.System.Metadata.Info) -> Node {
                Node(inode: info.inode, device: info.device)
            }

            private static func same(_ lhs: File.System.Metadata.Info?, _ rhs: File.System.Metadata.Info?) -> Bool {
                guard let lhs, let rhs else { return lhs == nil && rhs == nil }
                return node(lhs) == node(rhs) && lhs.size == rhs.size && lhs.times.modification == rhs.times.modification
            }

            private func watch(_ target: File.Path) async throws(File.Watch.Error) -> Watched? {
                let descriptor: Kernel.Descriptor
                do throws(Kernel.File.Open.Error) {
                    descriptor = try File.Watch.Subscription.descriptor(at: target)
                } catch {
                    guard File.System.Stat.exists(at: target) else { return nil }
                    throw .open(target, error)
                }

                let registration: Kernel.Event.Registration
                do throws(Kernel.Event.Failure) {
                    registration = try await events.register(descriptor, for: Self.interest)
                } catch {
                    throw .events(error)
                }

                let node: Node
                do throws(Kernel.File.Stats.Error) {
                    let stats = try Kernel.File.Stats.get(descriptor: registration.descriptor)
                    node = Node(inode: stats.inode, device: stats.device)
                } catch {
                    await Kernel.Event.Registration.close(registration)
                    throw .stats(target, error)
                }

                let task = Task { [signal, interest = Self.interest] in
                    do throws(Kernel.Event.Failure) {
                        let _: Void = try await registration.perform(for: interest) {
                            (_: borrowing Kernel.Descriptor) throws(Kernel.Event.Failure) -> Void? in
                            signal.raise()
                            return nil
                        }
                    } catch {
                        return
                    }
                }
                return Watched(subscription: File.Watch.Subscription(registration: registration, task: task), node: node)
            }

            private func finish() async {
                finished = true
                let removed = [parent.take(), file.take()].compactMap { $0?.subscription }
                await File.Watch.Subscription.close(removed)
            }
        }

    #endif
#endif
