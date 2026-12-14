#if IO
    #if os(Linux)
        public import Thread_Completion
        public import Kernel
        public import Memory

        extension IO where Capabilities == File.System.IO.Capabilities {

            public func register(
                slots count: Memory.Pool.Count,
                size: Memory.Address.Count
            ) async throws(File.System.IO.Error) {
                guard let completion = capabilities.completion else { throw .lease(.absent) }
                do throws(POSIX.Kernel.Completion.Error) {
                    try await completion.register(slots: count, size: size)
                } catch {
                    throw .lease(.kernel(error))
                }
            }

            public func lease(
                minimum: Memory.Address.Count
            ) async throws(File.System.IO.Error) -> POSIX.Kernel.Lease {
                guard let completion = capabilities.completion else { throw .lease(.absent) }
                do throws(POSIX.Kernel.Lease.Error) {
                    return try await completion.lease(slot: minimum)
                } catch {
                    throw .lease(error)
                }
            }

            public func read(
                from fd: borrowing POSIX.Kernel.Descriptor,
                into lease: inout POSIX.Kernel.Lease,
                offset: POSIX.Kernel.File.Offset? = nil
            ) async throws(File.System.IO.Error) -> Cardinal {
                guard let completion = capabilities.completion else { throw .lease(.absent) }
                let descriptor = try Self.duplicate(fd)
                do throws(POSIX.Kernel.Completion.Failure) {
                    return try await completion.read(into: &lease, from: consume descriptor, offset: offset)
                } catch {
                    throw error.fileSystemError
                }
            }

            public func write(
                to fd: borrowing POSIX.Kernel.Descriptor,
                from lease: borrowing POSIX.Kernel.Lease,
                offset: POSIX.Kernel.File.Offset? = nil
            ) async throws(File.System.IO.Error) -> Cardinal {
                guard let completion = capabilities.completion else { throw .lease(.absent) }
                let descriptor = try Self.duplicate(fd)
                do throws(POSIX.Kernel.Completion.Failure) {
                    return try await completion.write(from: lease, to: consume descriptor, offset: offset)
                } catch {
                    throw error.fileSystemError
                }
            }
        }

        extension IO where Capabilities == File.System.IO.Capabilities {

            private static func duplicate(
                _ fd: borrowing POSIX.Kernel.Descriptor
            ) throws(File.System.IO.Error) -> POSIX.Kernel.Descriptor {
                do throws(POSIX.Kernel.Descriptor.Duplicate.Error) {
                    return try POSIX.Kernel.Descriptor.Duplicate.duplicate(fd)
                } catch {
                    throw .platform(error.code)
                }
            }
        }
    #endif
#endif
