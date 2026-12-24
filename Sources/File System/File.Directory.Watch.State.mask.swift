#if Watch
    #if os(Linux)

        import Thread_Event
        import Kernel
        import Kernel_File
        import Kernel_Event

        extension File.Directory.Watch.State {
            internal static var mask: Kernel.File.Inotify.Mask {
                [.create, .delete, .movedFrom, .movedTo, .deleteSelf, .moveSelf, .noFollow, .onlyDirectory]
            }

            internal func watch(_ path: File.Path) async throws(File.Directory.Watch.Error) -> Bool {
                guard !finished else { return false }
                let limit = Int(clamping: options.limit)
                guard watched.count < limit else { throw .limit(limit) }

                let instance = try await open(for: path)
                let watch: Kernel.File.Inotify.Watch
                do throws(Kernel.File.Inotify.Error) {
                    watch = try instance.add(path, mask: Self.mask)
                } catch {
                    let failure = Kernel.File.Open.Error(error)
                    if case .handle(.limit) = failure { throw .open(path, failure) }
                    guard path == root else { return false }
                    throw .open(path, failure)
                }

                let former = paths.updateValue(path, forKey: watch)
                if let former, former != path {
                    await drop(former)
                }
                watched[path] = File.Watch.Subscription(watch: watch)
                queue(path)
                return true
            }

            private func open(for path: File.Path) async throws(File.Directory.Watch.Error) -> File.Watch.Instance {
                if let instance { return instance }
                let opened: File.Watch.Instance
                do throws(File.Watch.Instance.Failure) {
                    opened = try await File.Watch.Instance.open(on: events) { [weak self] batch in
                        guard let state = self else { return false }
                        await state.receive(batch)
                        return true
                    }
                } catch {
                    switch error {
                    case .events(let failure): throw .events(failure)
                    case .inotify(let failure): throw .open(path, Kernel.File.Open.Error(failure))
                    }
                }
                instance = opened
                return opened
            }

            internal func receive(
                _ batch: Result<[Kernel.File.Inotify.Event], Kernel.File.Inotify.Error>
            ) async {
                guard !finished else { return }
                switch batch {
                case .success(let events):
                    await apply(events)

                case .failure(let error):
                    failure = .open(root, Kernel.File.Open.Error(error))
                }
                signal.raise()
            }

            private func apply(_ events: [Kernel.File.Inotify.Event]) async {
                var changed: [File.Path] = []
                var overflowed = false
                for event in events {
                    if event.mask.contains(.overflow) { overflowed = true }
                    guard let watch = event.watch, let path = paths[watch] else { continue }
                    if !changed.contains(path) { changed.append(path) }
                    guard event.mask.contains(.ignored) else { continue }
                    paths[watch] = nil
                    watched[path] = nil
                    if path == root { failure = .removed(root) }
                }
                guard failure == nil else { return }
                if overflowed {
                    await scan()
                    return
                }
                for path in changed where path == root || watched[path] != nil {
                    do throws(File.Directory.Watch.Error) {
                        try await rescan(path)
                    } catch {
                        failure = if case .list = error, path == root { .removed(root) } else { error }
                        return
                    }
                }
            }

            private func scan() async {
                await drop(root)
                do throws(File.Directory.Watch.Error) {
                    try await watch(subtree: root)
                } catch {
                    failure = if case .open(root, .path) = error { .removed(root) } else { error }
                }
            }

            internal func drop(_ path: File.Path) async {
                let dropped = watched.keys.filter { $0.hasPrefix(path) }
                pending.removeAll { $0.hasPrefix(path) }
                for path in dropped {
                    guard let subscription = watched.removeValue(forKey: path) else { continue }
                    guard paths[subscription.watch] == path else { continue }
                    paths[subscription.watch] = nil
                    instance?.remove(subscription.watch)
                }
            }

            internal func finish() async {
                finished = true
                watched.removeAll()
                paths.removeAll()
                pending.removeAll()
                if let removed = instance.take() {
                    await removed.close()
                }
            }
        }

    #endif
#endif
