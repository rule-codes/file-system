#if Watch
    #if os(Linux)

        import Thread_Event
        import Kernel
        import Kernel_File
        import Kernel_Event

        extension File.Watch {

            internal struct Instance: Sendable {
                internal let registration: Kernel.Event.Registration

                internal let task: Task<Void, Never>
            }
        }

        extension File.Watch.Instance {

            internal typealias Batch = Result<[Kernel.File.Inotify.Event], Kernel.File.Inotify.Error>

            internal static func open(
                on events: Kernel.Event.Actor,
                deliver: @escaping @Sendable (Batch) async -> Bool
            ) async throws(Failure) -> File.Watch.Instance {
                let descriptor: Kernel.Descriptor
                do throws(Kernel.File.Inotify.Error) {
                    descriptor = try Kernel.File.Inotify.create()
                } catch {
                    throw .inotify(error)
                }

                let registration: Kernel.Event.Registration
                do throws(Kernel.Event.Failure) {
                    registration = try await events.register(descriptor, for: .read)
                } catch {
                    throw .events(error)
                }

                let task = Task {
                    while true {
                        let batch: Batch
                        do throws(Kernel.Event.Failure) {
                            batch = try await registration.perform(for: .read) {
                                (descriptor: borrowing Kernel.Descriptor) throws(Kernel.Event.Failure) -> Batch? in
                                do throws(Kernel.File.Inotify.Error) {
                                    return .success(try Kernel.File.Inotify.read(from: descriptor))
                                } catch {
                                    return error == .wouldBlock ? nil : .failure(error)
                                }
                            }
                        } catch {
                            return
                        }
                        guard await deliver(batch), case .success = batch else { return }
                    }
                }
                return File.Watch.Instance(registration: registration, task: task)
            }

            internal func add(
                _ path: File.Path,
                mask: Kernel.File.Inotify.Mask
            ) throws(Kernel.File.Inotify.Error) -> Kernel.File.Inotify.Watch {
                try Kernel.File.Inotify.add(watch: path.view, mask: mask, to: registration.descriptor)
            }

            internal func remove(_ watch: Kernel.File.Inotify.Watch) {
                do throws(Kernel.File.Inotify.Error) {
                    try Kernel.File.Inotify.remove(watch, from: registration.descriptor)
                } catch {
                    return
                }
            }

            internal consuming func close() async {
                let task = task
                let registration = registration
                _ = consume self
                task.cancel()
                await task.value
                await Kernel.Event.Registration.close(registration)
            }
        }

    #elseif os(Windows)

        import Thread

        extension File.Watch {

            internal struct Instance: Sendable {
                internal let port: Port

                internal let task: Task<Void, Never>
            }
        }

    #endif
#endif
