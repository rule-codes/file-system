#if Watch
    #if os(Windows)

        import Kernel
        import Kernel_File
        import Microsoft_Windows_32_Kernel_Directory

        extension File.Watch.State {
            private static var entries: UInt { 1 }

            private static var holder: UInt { 2 }

            internal func watch(_ target: File.Path) async throws(File.Watch.Error) -> Watched? {
                let node: Node
                do throws(Kernel.File.Stats.Error) {
                    node = Self.node(try File.System.Stat.info(at: target))
                } catch {
                    guard File.System.Stat.exists(at: target) else { return nil }
                    throw .stats(target, error)
                }
                if target == directory {
                    try arm()
                }
                return Watched(subscription: File.Watch.Subscription(), node: node)
            }

            private func arm() throws(File.Watch.Error) {
                guard instance == nil else { return }
                do throws(File.Watch.Instance.Failure) {
                    let opened = try File.Watch.Instance.open { [weak self] completion in
                        guard let state = self else { return false }
                        await state.receive(completion)
                        return true
                    }
                    instance = opened
                    requests[Self.entries] = try opened.add(
                        directory,
                        filter: [.fileName, .directoryName, .attributes, .size, .lastWrite, .creation],
                        subtree: false,
                        key: Self.entries
                    )
                    if let parent = directory.parent {
                        requests[Self.holder] = try opened.add(
                            parent,
                            filter: [.directoryName],
                            subtree: false,
                            key: Self.holder
                        )
                    }
                } catch {
                    throw .open(directory, Kernel.File.Open.Error(error))
                }
            }

            internal func receive(_ completion: File.Watch.Instance.Completion) async {
                guard !finished, let request = requests[completion.key] else { return }
                defer { signal.raise() }
                do throws(Microsoft.Windows32.Kernel.Directory.Changes.Error) {
                    guard !completion.failed else {
                        request.failed()
                        lose(completion.key)
                        return
                    }
                    _ = try request.batch(length: completion.count)
                    try request.start()
                } catch {
                    lose(completion.key)
                }
            }

            private func lose(_ key: UInt) {
                requests[key] = nil
                if key == Self.entries { parent = nil }
            }

            internal func release(_: [Watched]) async {}
        }

    #endif
#endif
