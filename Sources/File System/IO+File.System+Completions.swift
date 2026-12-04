#if IO
    #if os(Linux)

        public import Thread_Executor
        public import IO_Kernel
        public import Kernel
        public import Memory
        public import Span
        public import Thread_Actor

        extension IO where Capabilities == File.System.IO.Capabilities {

            public static func completions(
                on completion: Kernel::Kernel.Completion.Actor,
                blockingOn executor: Kernel::Kernel.Thread.Executor
            ) -> IO<File.System.IO.Capabilities> {
                let thread = Kernel::Kernel.Thread.Actor(executor: executor)
                let capabilities = File.System.IO.Capabilities(
                    open: { path, mode throws(File.System.IO.Error) in
                        try await thread.open(path, mode: mode)
                    },
                    close: { fd in
                        await thread.close(consume fd)
                    },
                    read: { fd, output throws(File.System.IO.Error) -> Int in
                        guard output.freeCapacity > 0 else { return 0 }
                        return try await unsafe output.withUnsafeMutableBufferPointer {
                            buffer,
                            initializedCount async throws(File.System.IO.Error) -> Int in
                            guard let base = unsafe buffer.baseAddress else {
                                preconditionFailure("an output span with free capacity has a base address")
                            }
                            let descriptor: Kernel::Kernel.Descriptor
                            do throws(Kernel::Kernel.Descriptor.Duplicate.Error) {
                                descriptor = try Kernel::Kernel.Descriptor.Duplicate.duplicate(fd)
                            } catch {
                                throw .platform(error.code)
                            }
                            let address = unsafe Memory.Address(base + initializedCount)
                            let length = Memory.Address.Count(UInt(buffer.count - initializedCount))
                            do throws(Kernel::Kernel.Completion.Failure) {
                                let count = try await completion.submit(
                                    .read(address: address, length: length, offset: nil),
                                    descriptor: consume descriptor
                                ) { event throws(Kernel::Kernel.Completion.Failure) in
                                    if let error = event.result.failure {
                                        throw Kernel::Kernel.Completion.Failure(error)
                                    }
                                    guard let value = event.result.value else {
                                        preconditionFailure("a successful completion carries a value")
                                    }
                                    return Int(value)
                                }
                                initializedCount += count
                                return count
                            } catch {
                                throw error.fileSystemError
                            }
                        }
                    },
                    write: { fd, bytes throws(File.System.IO.Error) -> Int in
                        guard !bytes.isEmpty else { return 0 }
                        return try await unsafe bytes.withUnsafeBufferPointer {
                            buffer async throws(File.System.IO.Error) -> Int in
                            guard let base = unsafe buffer.baseAddress else {
                                preconditionFailure("a span with elements has a base address")
                            }
                            let descriptor: Kernel::Kernel.Descriptor
                            do throws(Kernel::Kernel.Descriptor.Duplicate.Error) {
                                descriptor = try Kernel::Kernel.Descriptor.Duplicate.duplicate(fd)
                            } catch {
                                throw .platform(error.code)
                            }
                            let address = unsafe Memory.Address(base)
                            let length = Memory.Address.Count(UInt(buffer.count))
                            do throws(Kernel::Kernel.Completion.Failure) {
                                return try await completion.submit(
                                    .write(address: address, length: length, offset: nil),
                                    descriptor: consume descriptor
                                ) { event throws(Kernel::Kernel.Completion.Failure) in
                                    if let error = event.result.failure {
                                        throw Kernel::Kernel.Completion.Failure(error)
                                    }
                                    guard let value = event.result.value else {
                                        preconditionFailure("a successful completion carries a value")
                                    }
                                    return Int(value)
                                }
                            } catch {
                                throw error.fileSystemError
                            }
                        }
                    },
                    stat: { path throws(File.System.IO.Error) in
                        try await thread.stat(path)
                    }
                )
                let runner = unsafe Self.Runner(
                    executor: { completion.unownedExecutor },
                    shutdown: {}
                )
                return IO(capabilities: capabilities, runner: runner)
            }
        }

    #endif
#endif
