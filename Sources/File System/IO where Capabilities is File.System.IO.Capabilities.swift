#if IO
    public import Memory
    public import Thread_Completion
    import Kernel
    import Kernel_File
    import Kernel_Completion
    public import Span
    public import Thread
    #if os(Linux)
        import Linux_Kernel
    #endif

    extension IO where Capabilities == File.System.IO.Capabilities {

        @inlinable
        public func open(
            _ path: borrowing File.Path,
            mode: Kernel.File.Open.Mode
        ) async throws(File.System.IO.Error) -> Kernel.Descriptor {
            try await capabilities.open(path, mode)
        }

        @inlinable
        public func stat(
            _ path: borrowing File.Path
        ) async throws(File.System.IO.Error) -> Kernel.File.Stats {
            try await capabilities.stat(path)
        }

        @inlinable
        public func read(
            from fd: borrowing Kernel.Descriptor,
            into output: inout Span<Byte>.Output
        ) async throws(File.System.IO.Error) -> Cardinal {
            let read = try await capabilities.read(fd, &output)
            return Cardinal(UInt(read))
        }

        @inlinable
        public func write(
            to fd: borrowing Kernel.Descriptor,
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
            from fd: borrowing Kernel.Descriptor,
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
            to fd: borrowing Kernel.Descriptor,
            from bytes: Span<Byte>
        ) async throws(File.System.IO.Error) -> Int {
            try await capabilities.write(fd, bytes)
        }

        @inlinable
        public func close(_ fd: consuming Kernel.Descriptor) async {
            await capabilities.close(consume fd)
        }
    }

    extension IO where Capabilities == File.System.IO.Capabilities {

        public static func `default`(
            on executor: Thread::Thread.Executor
        ) -> IO<File.System.IO.Capabilities> {
            #if os(Linux)
                if Kernel.IO.Uring.isSupported {
                    let proactor: Kernel.Completion.Actor?
                    do throws(Kernel.Completion.Error) {
                        proactor = try Kernel.Completion.Actor.shared()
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
            on executor: Thread::Thread.Executor
        ) -> IO<File.System.IO.Capabilities> {
            let actor = Thread::Thread.Actor(executor: executor)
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
            let runner = Self.Runner(
                actor: actor,
                shutdown: {

                }
            )
            return IO(capabilities: capabilities, runner: runner)
        }
    }

    #if os(Linux)

        extension IO where Capabilities == File.System.IO.Capabilities {

            public static func completions(
                on completion: Kernel.Completion.Actor,
                blockingOn executor: Thread::Thread.Executor
            ) -> IO<File.System.IO.Capabilities> {
                let thread = Thread::Thread.Actor(executor: executor)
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
                            let descriptor: Kernel.Descriptor
                            do throws(Kernel.Descriptor.Duplicate.Error) {
                                descriptor = try Kernel.Descriptor.Duplicate.duplicate(fd)
                            } catch {
                                throw .platform(error.code)
                            }
                            let address = unsafe Memory.Address(base + initializedCount)
                            let length = Memory.Address.Count(UInt(buffer.count - initializedCount))
                            do throws(Kernel.Completion.Failure) {
                                let count = try await completion.submit(
                                    .read(address: address, length: length, offset: nil),
                                    descriptor: consume descriptor
                                ) { event throws(Kernel.Completion.Failure) in
                                    if let error = event.result.failure {
                                        throw Kernel.Completion.Failure(error)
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
                            let descriptor: Kernel.Descriptor
                            do throws(Kernel.Descriptor.Duplicate.Error) {
                                descriptor = try Kernel.Descriptor.Duplicate.duplicate(fd)
                            } catch {
                                throw .platform(error.code)
                            }
                            let address = unsafe Memory.Address(base)
                            let length = Memory.Address.Count(UInt(buffer.count))
                            do throws(Kernel.Completion.Failure) {
                                return try await completion.submit(
                                    .write(address: address, length: length, offset: nil),
                                    descriptor: consume descriptor
                                ) { event throws(Kernel.Completion.Failure) in
                                    if let error = event.result.failure {
                                        throw Kernel.Completion.Failure(error)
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
                    },
                    completion: completion
                )
                let runner = Self.Runner(
                    actor: completion,
                    shutdown: {}
                )
                return IO(capabilities: capabilities, runner: runner)
            }
        }

    #endif

    #if os(Linux)

        extension IO where Capabilities == File.System.IO.Capabilities {

            public func register(
                slots count: Memory.Pool.Count,
                size: Memory.Address.Count
            ) async throws(File.System.IO.Error) {
                guard let completion = capabilities.completion else { throw .lease(.absent) }
                do throws(Kernel.Completion.Error) {
                    try await completion.register(slots: count, size: size)
                } catch {
                    throw .lease(.kernel(error))
                }
            }

            public func lease(
                minimum: Memory.Address.Count
            ) async throws(File.System.IO.Error) -> Kernel.Lease {
                guard let completion = capabilities.completion else { throw .lease(.absent) }
                do throws(Kernel.Lease.Error) {
                    return try await completion.lease(slot: minimum)
                } catch {
                    throw .lease(error)
                }
            }

            public func read(
                from fd: borrowing Kernel.Descriptor,
                into lease: inout Kernel.Lease,
                offset: Kernel.File.Offset? = nil
            ) async throws(File.System.IO.Error) -> Cardinal {
                guard let completion = capabilities.completion else { throw .lease(.absent) }
                let descriptor = try Self.duplicate(fd)
                do throws(Kernel.Completion.Failure) {
                    return try await completion.read(into: &lease, from: consume descriptor, offset: offset)
                } catch {
                    throw error.fileSystemError
                }
            }

            public func write(
                to fd: borrowing Kernel.Descriptor,
                from lease: borrowing Kernel.Lease,
                offset: Kernel.File.Offset? = nil
            ) async throws(File.System.IO.Error) -> Cardinal {
                guard let completion = capabilities.completion else { throw .lease(.absent) }
                let descriptor = try Self.duplicate(fd)
                do throws(Kernel.Completion.Failure) {
                    return try await completion.write(from: lease, to: consume descriptor, offset: offset)
                } catch {
                    throw error.fileSystemError
                }
            }
        }

        extension IO where Capabilities == File.System.IO.Capabilities {

            private static func duplicate(
                _ fd: borrowing Kernel.Descriptor
            ) throws(File.System.IO.Error) -> Kernel.Descriptor {
                do throws(Kernel.Descriptor.Duplicate.Error) {
                    return try Kernel.Descriptor.Duplicate.duplicate(fd)
                } catch {
                    throw .platform(error.code)
                }
            }
        }
    #endif
#endif
