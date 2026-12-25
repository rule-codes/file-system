#if Watch
    #if os(Windows)

        import Error
        import Kernel
        import Microsoft_Windows_32_Kernel_Directory
        import Microsoft_Windows_32_Kernel_IO
        import Thread

        extension File.Watch.Instance {

            internal static func open(
                deliver: @escaping @Sendable (Completion) async -> Bool
            ) throws(Failure) -> File.Watch.Instance {
                let port: Port
                do throws(Microsoft.Windows32.Kernel.IO.Completion.Port.Error) {
                    port = Port(descriptor: try Microsoft.Windows32.Kernel.IO.Completion.Port.create(threads: 1))
                } catch {
                    throw .port(error)
                }

                let task = Task(executorPreference: Thread.Executor()) {
                    while true {
                        let completion: Completion
                        do throws(Microsoft.Windows32.Kernel.IO.Completion.Port.Error) {
                            let item = try Microsoft.Windows32.Kernel.IO.Completion.Port.Dequeue.single(
                                port.descriptor,
                                timeout: .max
                            )
                            completion = Completion(item)
                        } catch {
                            return
                        }
                        guard completion.key != 0, await deliver(completion) else { return }
                    }
                }
                return File.Watch.Instance(port: port, task: task)
            }

            internal func add(
                _ path: File.Path,
                filter: Microsoft.Windows32.Kernel.Directory.Changes.Filter,
                subtree: Bool,
                key: UInt
            ) throws(Failure) -> Microsoft.Windows32.Kernel.Directory.Changes.Request {
                let request: Microsoft.Windows32.Kernel.Directory.Changes.Request
                do throws(Microsoft.Windows32.Kernel.Directory.Changes.Error) {
                    request = try .init(path: path.view, filter: filter, subtree: subtree)
                } catch {
                    throw .changes(error)
                }
                do throws(Microsoft.Windows32.Kernel.IO.Completion.Port.Error) {
                    try Microsoft.Windows32.Kernel.IO.Completion.Port.associate(
                        port.descriptor,
                        handle: request.descriptor,
                        key: .init(integerLiteral: key)
                    )
                } catch {
                    throw .port(error)
                }
                do throws(Microsoft.Windows32.Kernel.Directory.Changes.Error) {
                    try request.start()
                } catch {
                    throw .changes(error)
                }
                return request
            }

            internal func stop() {
                do throws(Microsoft.Windows32.Kernel.IO.Completion.Port.Error) {
                    try unsafe Microsoft.Windows32.Kernel.IO.Completion.Port.post(port.descriptor)
                } catch {
                    preconditionFailure("A watch's completion port refused the packet that ends its thread: \(error)")
                }
            }

            internal func close() async {
                stop()
                await task.value
            }
        }

        extension Kernel.File.Open.Error {

            internal init(_ failure: File.Watch.Instance.Failure) {
                switch failure {
                case .port(let error):
                    switch error {
                    case .create(let code), .associate(let code), .dequeue(let code), .post(let code),
                        .read(let code), .write(let code), .result(let code), .notification(let code):
                        self = .platform(.init(code: code))

                    case .timeout:
                        self = .handle(.invalid)
                    }

                case .changes(let error):
                    switch error {
                    case .open(let code), .request(let code):
                        self = .platform(.init(code: .win32(code)))

                    case .malformed:
                        self = .handle(.invalid)
                    }
                }
            }
        }

    #endif
#endif
