#if IO
    public import IO_Kernel
    public import Kernel
    public import Span
    public import Thread_Executor
    import Memory
    import Thread_Actor

    #if os(Linux)
        import Linux_Kernel_IO_Uring
    #endif

    extension IO where Capabilities == File.System.IO.Capabilities {

        @inlinable
        public func open(
            _ path: borrowing File.Path,
            mode: Kernel::Kernel.File.Open.Mode
        ) async throws(File.System.IO.Error) -> Kernel::Kernel.Descriptor {
            try await capabilities.open(path, mode)
        }

        @inlinable
        public func stat(
            _ path: borrowing File.Path
        ) async throws(File.System.IO.Error) -> Kernel::Kernel.File.Stats {
            try await capabilities.stat(path)
        }

        /// Reads into `output` from `fd`, and returns how many bytes it read.
        @inlinable
        public func read(
            from fd: borrowing Kernel::Kernel.Descriptor,
            into output: inout Span<Byte>.Output
        ) async throws(File.System.IO.Error) -> Cardinal {
            let read = try await capabilities.read(fd, &output)
            return Cardinal(UInt(read))
        }

        /// Writes `bytes` to `fd`, and returns how many bytes it wrote.
        @inlinable
        public func write(
            to fd: borrowing Kernel::Kernel.Descriptor,
            from bytes: Span<Byte>
        ) async throws(File.System.IO.Error) -> Cardinal {
            let written = try await capabilities.write(fd, bytes)
            return Cardinal(UInt(written))
        }

        @available(
            *,
            deprecated,
            message: "read(from:into:) returns a Cardinal; where an Int is needed, convert it with Int(clamping:)"
        )
        @_disfavoredOverload
        @inlinable
        public func read(
            from fd: borrowing Kernel::Kernel.Descriptor,
            into output: inout Span<Byte>.Output
        ) async throws(File.System.IO.Error) -> Int {
            try await capabilities.read(fd, &output)
        }

        @available(
            *,
            deprecated,
            message: "write(to:from:) returns a Cardinal; where an Int is needed, convert it with Int(clamping:)"
        )
        @_disfavoredOverload
        @inlinable
        public func write(
            to fd: borrowing Kernel::Kernel.Descriptor,
            from bytes: Span<Byte>
        ) async throws(File.System.IO.Error) -> Int {
            try await capabilities.write(fd, bytes)
        }

        @inlinable
        public func close(_ fd: consuming Kernel::Kernel.Descriptor) async {
            await capabilities.close(consume fd)
        }

        @inlinable
        public var unownedExecutor: UnownedSerialExecutor {
            unsafe runner.executor()
        }
    }

    extension IO where Capabilities == File.System.IO.Capabilities {

        public static func `default`(
            on executor: Kernel::Kernel.Thread.Executor
        ) -> IO<File.System.IO.Capabilities> {
            #if os(Linux)
                if Linux.Kernel.IO.Uring.isSupported {
                    let proactor: Kernel::Kernel.Completion.Actor?
                    do throws(Kernel::Kernel.Completion.Error) {
                        proactor = try Kernel::Kernel.Completion.Actor.shared()
                    } catch {
                        proactor = nil
                    }
                    if let proactor {
                        return .completions(on: proactor, blockingOn: executor)
                    }
                }
            #endif
            return .blocking(on: executor)
        }
    }

    extension IO where Capabilities == File.System.IO.Capabilities {

        public static func blocking(
            on executor: Kernel::Kernel.Thread.Executor
        ) -> IO<File.System.IO.Capabilities> {
            let actor = Kernel::Kernel.Thread.Actor(executor: executor)
            let capabilities = File.System.IO.Capabilities(
                open: { path, mode throws(File.System.IO.Error) in
                    try await actor.open(path, mode: mode)
                },
                close: { fd in
                    await actor.close(consume fd)
                },
                read: { fd, buf throws(File.System.IO.Error) in
                    let read: Cardinal = try await actor.read(from: fd, into: &buf)
                    return Int(clamping: read)
                },
                write: { fd, buf throws(File.System.IO.Error) in
                    let written: Cardinal = try await actor.write(to: fd, from: buf)
                    return Int(clamping: written)
                },
                stat: { path throws(File.System.IO.Error) in
                    try await actor.stat(path)
                }
            )
            let runner = unsafe Self.Runner(
                executor: { unsafe actor.unownedExecutor },
                shutdown: {

                }
            )
            return IO(capabilities: capabilities, runner: runner)
        }
    }

    #if os(Linux)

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
                            guard let base = buffer.baseAddress else {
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
                            guard let base = buffer.baseAddress else {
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
                    executor: { unsafe completion.unownedExecutor },
                    shutdown: {}
                )
                return IO(capabilities: capabilities, runner: runner)
            }
        }

    #endif
#endif
