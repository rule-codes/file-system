#if Watch
    import Kernel
    import Kernel_File

    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

        import Thread_Event
        import Kernel_Event

        extension File.Watch {

            internal struct Subscription: Sendable {
                internal let registration: Kernel.Event.Registration

                internal let task: Task<Void, Never>
            }
        }

        extension File.Watch.Subscription {

            internal static var interest: Kernel.Event.Interest { [.change, .rename, .delete, .revoke] }

            internal static func descriptor(
                at path: File.Path,
                options: Kernel.File.Open.Options = []
            ) throws(Kernel.File.Open.Error) -> Kernel.Descriptor {
                try Kernel.File.Open.open(
                    path: path.view,
                    mode: .read,
                    permissions: Kernel.File.Permissions(rawValue: 0),
                    options: options.union([.eventOnly, .execClose])
                )
            }

            internal static func close(_ removed: consuming [Self]) async {
                let tasks = removed.map(\.task)
                var registrations = removed.map(\.registration)
                _ = consume removed
                for task in tasks { task.cancel() }
                for task in tasks { await task.value }
                while !registrations.isEmpty {
                    await Kernel.Event.Registration.close(registrations.removeLast())
                }
            }
        }

    #elseif os(Linux)

        extension File.Watch {

            internal struct Subscription: Sendable {
                internal let watch: Kernel.File.Inotify.Watch
            }
        }

    #elseif os(Windows)

        extension File.Watch {

            internal struct Subscription: Sendable {}
        }

    #endif
#endif
