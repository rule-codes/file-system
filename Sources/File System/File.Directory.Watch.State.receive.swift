#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

        import Thread_Event
        import Kernel
        import Kernel_File
        import Kernel_Event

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
