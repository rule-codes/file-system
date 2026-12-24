#if Watch
    #if os(Linux)

        import Thread_Event
        import Kernel
        import Kernel_File
        import Kernel_Event

        extension File.Watch.State {
            internal static var mask: Kernel.File.Inotify.Mask {
                [.modify, .attributes, .closeWrite, .create, .delete, .movedFrom, .movedTo, .deleteSelf, .moveSelf]
            }

            internal func watch(_ target: File.Path) async throws(File.Watch.Error) -> Watched? {
                let instance = try await open(for: target)

                let node: Node
                do throws(Kernel.File.Stats.Error) {
                    node = Self.node(try File.System.Stat.info(at: target))
                } catch {
                    guard File.System.Stat.exists(at: target) else { return nil }
                    throw .stats(target, error)
                }

                let watch: Kernel.File.Inotify.Watch
                do throws(Kernel.File.Inotify.Error) {
                    watch = try instance.add(target, mask: Self.mask)
                } catch {
                    guard File.System.Stat.exists(at: target) else { return nil }
                    throw .open(target, Kernel.File.Open.Error(error))
                }
                return Watched(subscription: File.Watch.Subscription(watch: watch), node: node)
            }

            private func open(for target: File.Path) async throws(File.Watch.Error) -> File.Watch.Instance {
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
                    case .inotify(let failure): throw .open(target, Kernel.File.Open.Error(failure))
                    }
                }
                instance = opened
                return opened
            }

            internal func receive(
                _ batch: Result<[Kernel.File.Inotify.Event], Kernel.File.Inotify.Error>
            ) async {
                guard !finished else { return }
                if case .success(let events) = batch {
                    for event in events {
                        if event.mask.contains(.overflow) {
                            seen = nil
                            await release([file.take()].compactMap { $0 })
                        }
                        guard event.mask.contains(.ignored), let watch = event.watch else { continue }
                        if file?.subscription.watch == watch { file = nil }
                        if parent?.subscription.watch == watch { parent = nil }
                    }
                } else {
                    parent = nil
                }
                signal.raise()
            }

            internal func release(_ removed: [Watched]) async {
                for watched in removed {
                    let watch = watched.subscription.watch
                    guard watch != file?.subscription.watch, watch != parent?.subscription.watch else { continue }
                    instance?.remove(watch)
                }
            }
        }

    #endif
#endif
