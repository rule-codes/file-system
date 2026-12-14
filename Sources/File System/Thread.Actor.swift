#if IO
    public import Kernel
    public import Span
    public import Thread

    extension Thread.Actor {

        public func open(
            _ path: borrowing File.Path,
            mode: POSIX.Kernel.File.Open.Mode
        ) throws(File.System.IO.Error) -> POSIX.Kernel.Descriptor {
            do throws(POSIX.Kernel.File.Open.Error) {

                var descriptor: POSIX.Kernel.Descriptor = .invalid
                descriptor = try POSIX.Kernel.File.Open.open(path: path.view, mode: mode, permissions: POSIX.Kernel.File.Permissions(rawValue: 0), options: [.execClose])
                return descriptor
            } catch {
                throw .open(error)
            }
        }

        public func stat(
            _ path: borrowing File.Path
        ) throws(File.System.IO.Error) -> POSIX.Kernel.File.Stats {
            do throws(POSIX.Kernel.File.Stats.Error) {
                return try POSIX.Kernel.File.Stats.get(path: path.view)
            } catch {
                throw .stat(error)
            }
        }

        public func read(
            from descriptor: borrowing POSIX.Kernel.Descriptor,
            into output: inout Span<Byte>.Output
        ) throws(File.System.IO.Error) -> Cardinal {
            do throws(POSIX.Kernel.IO.Read.Error) {
                return try POSIX.Kernel.IO.Read.read(descriptor, into: &output)
            } catch {
                throw .read(error)
            }
        }

        public func write(
            to descriptor: borrowing POSIX.Kernel.Descriptor,
            from bytes: Span<Byte>
        ) throws(File.System.IO.Error) -> Cardinal {
            do throws(POSIX.Kernel.IO.Write.Error) {
                return try POSIX.Kernel.IO.Write.write(descriptor, from: bytes)
            } catch {
                throw .write(error)
            }
        }

        @available(
            *,
            deprecated,
            message: "read(from:into:) returns a Cardinal; where an Int is needed, convert it with Int(clamping:)"
        )
        @_disfavoredOverload
        public func read(
            from descriptor: borrowing POSIX.Kernel.Descriptor,
            into output: inout Span<Byte>.Output
        ) throws(File.System.IO.Error) -> Int {
            let read: Cardinal = try read(from: descriptor, into: &output)
            return Int(clamping: read)
        }

        @available(
            *,
            deprecated,
            message: "write(to:from:) returns a Cardinal; where an Int is needed, convert it with Int(clamping:)"
        )
        @_disfavoredOverload
        public func write(
            to descriptor: borrowing POSIX.Kernel.Descriptor,
            from bytes: Span<Byte>
        ) throws(File.System.IO.Error) -> Int {
            let written: Cardinal = try write(to: descriptor, from: bytes)
            return Int(clamping: written)
        }

        public func close(_ descriptor: consuming POSIX.Kernel.Descriptor) {
            do throws(POSIX.Kernel.Close.Error) {
                try POSIX.Kernel.Close.close(consume descriptor)
            } catch {

            }
        }
    }
#endif
