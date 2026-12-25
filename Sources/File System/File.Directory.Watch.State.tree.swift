#if Watch
    #if os(Windows)

        import Kernel
        import Kernel_File
        import Microsoft_Windows_32_Kernel_Directory

        extension File.Directory.Watch.State {
            private static var tree: UInt { 1 }

            private static var holder: UInt { 2 }

            internal func watch(_ path: File.Path) async throws(File.Directory.Watch.Error) -> Bool {
                guard !finished else { return false }
                let limit = Int(clamping: options.limit)
                guard watched.count < limit else { throw .limit(limit) }

                if path == root {
                    try arm()
                } else {
                    guard File.System.Stat.isDirectory(at: path) else { return false }
                }
                watched[path] = File.Watch.Subscription()
                queue(path)
                return true
            }

            private func arm() throws(File.Directory.Watch.Error) {
                guard instance == nil else { return }
                do throws(File.Watch.Instance.Failure) {
                    let opened = try File.Watch.Instance.open { [weak self] completion in
                        guard let state = self else { return false }
                        await state.receive(completion)
                        return true
                    }
                    instance = opened
                    requests[Self.tree] = try opened.add(
                        root,
                        filter: [.fileName, .directoryName],
                        subtree: true,
                        key: Self.tree
                    )
                    if let parent = root.parent {
                        requests[Self.holder] = try opened.add(
                            parent,
                            filter: [.directoryName],
                            subtree: false,
                            key: Self.holder
                        )
                    }
                } catch {
                    throw .open(root, Kernel.File.Open.Error(error))
                }
            }

            internal func receive(_ completion: File.Watch.Instance.Completion) async {
                guard !finished, let request = requests[completion.key] else { return }
                defer { signal.raise() }

                let batch: Microsoft.Windows32.Kernel.Directory.Changes.Batch
                do throws(Microsoft.Windows32.Kernel.Directory.Changes.Error) {
                    guard !completion.failed else {
                        request.failed()
                        lose(completion.key)
                        return
                    }
                    batch = try request.batch(length: completion.count)
                    try request.start()
                } catch {
                    lose(completion.key)
                    return
                }

                guard completion.key == Self.tree else {
                    if !File.System.Stat.isDirectory(at: root) { failure = .removed(root) }
                    return
                }
                await take(batch)
            }

            internal func take(_ batch: Microsoft.Windows32.Kernel.Directory.Changes.Batch) async {
                switch batch {
                case .records(let records):
                    await apply(records)

                case .overflow:
                    await scan()
                }
                signal.raise()
            }

            private func lose(_ key: UInt) {
                requests[key] = nil
                if key == Self.tree { failure = .removed(root) }
            }

            private func apply(_ records: [Microsoft.Windows32.Kernel.Directory.Changes.Record]) async {
                var directories: [[Swift.Substring]: File.Path] = [:]
                for path in watched.keys {
                    directories[components(of: path)] = path
                }
                var changed: [File.Path] = []
                for record in records {
                    let name = Swift.String(decoding: record.name, as: UTF16.self)
                    let holder = Array(name.split(separator: "\\").dropLast())
                    guard let path = directories[holder], !changed.contains(path) else { continue }
                    changed.append(path)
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

            private func components(of path: File.Path) -> [Swift.Substring] {
                Swift.String(path).dropFirst(Swift.String(root).count).split { $0 == "\\" || $0 == "/" }
            }

            private func scan() async {
                await drop(root)
                do throws(File.Directory.Watch.Error) {
                    try await watch(subtree: root)
                } catch {
                    failure = if case .list = error { .removed(root) } else { error }
                }
            }

            internal func drop(_ path: File.Path) async {
                pending.removeAll { $0.hasPrefix(path) }
                for dropped in watched.keys.filter({ $0.hasPrefix(path) }) {
                    watched[dropped] = nil
                }
            }

            internal func finish() async {
                finished = true
                watched.removeAll()
                pending.removeAll()
                requests.removeAll()
                if let removed = instance.take() {
                    await removed.close()
                }
            }
        }

    #endif
#endif
