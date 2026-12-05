#if IO
    public import IO_Kernel
    public import Kernel
    public import Span
    public import Thread_Actor

    extension Kernel.Thread.Actor {

        public func open(
            _ path: borrowing File.Path,
            mode: Kernel.File.Open.Mode
        ) throws(File.System.IO.Error) -> Kernel.Descriptor {
            do throws(Kernel.File.Open.Error) {

                var descriptor: Kernel.Descriptor = .invalid
                descriptor = try Kernel.File.Open.open(
                    path: path.view,
                    mode: mode,
                    options: [.execClose],
                    permissions: Kernel.File.Permissions(rawValue: 0)
                )
                return descriptor
            } catch {
                throw .open(error)
            }
        }

        public func stat(
            _ path: borrowing File.Path
        ) throws(File.System.IO.Error) -> Kernel.File.Stats {
            do throws(Kernel.File.Stats.Error) {
                return try Kernel.File.Stats.get(path: path.view)
            } catch {
                throw .stat(error)
            }
        }

        /// Reads into `output` from `descriptor`, and returns how many bytes it read.
        public func read(
            from descriptor: borrowing Kernel.Descriptor,
            into output: inout Span<Byte>.Output
        ) throws(File.System.IO.Error) -> Cardinal {
            do throws(Kernel.IO.Read.Error) {
                let read = try Kernel.IO.Read.read(descriptor, into: &output)
                return Cardinal(UInt(read))
            } catch {
                throw .read(error)
            }
        }

        /// Writes `bytes` to `descriptor`, and returns how many bytes it wrote.
        public func write(
            to descriptor: borrowing Kernel.Descriptor,
            from bytes: Span<Byte>
        ) throws(File.System.IO.Error) -> Cardinal {
            do throws(Kernel.IO.Write.Error) {
                let written = try Kernel.IO.Write.write(descriptor, from: bytes)
                return Cardinal(UInt(written))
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
            from descriptor: borrowing Kernel.Descriptor,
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
            to descriptor: borrowing Kernel.Descriptor,
            from bytes: Span<Byte>
        ) throws(File.System.IO.Error) -> Int {
            let written: Cardinal = try write(to: descriptor, from: bytes)
            return Int(clamping: written)
        }

        public func close(_ descriptor: consuming Kernel.Descriptor) {
            do throws(Kernel.Close.Error) {
                try Kernel.Close.close(consume descriptor)
            } catch {

            }
        }
    }
#endif
