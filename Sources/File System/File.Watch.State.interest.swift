#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

        import Thread_Event
        import Kernel
        import Kernel_File
        import Kernel_Event

        extension File.Watch.State {
            private static let interest = File.Watch.Subscription.interest.union(.attributes)

            internal func watch(_ target: File.Path) async throws(File.Watch.Error) -> Watched? {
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

            internal func release(_ removed: [Watched]) async {
                await File.Watch.Subscription.close(removed.map(\.subscription))
            }
        }

    #endif
#endif
