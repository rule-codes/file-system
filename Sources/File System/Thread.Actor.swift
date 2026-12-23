#if IO
    public import Kernel
    import Kernel_File
    public import Span
    public import Thread

    extension Thread.Actor {

        public func open(
            _ path: borrowing File.Path,
            mode: Kernel.File.Open.Mode,
            permissions: Kernel.File.Permissions = Kernel.File.Permissions(rawValue: 0o644),
            options: Kernel.File.Open.Options = [.execClose]
        ) throws(File.System.IO.Error) -> Kernel.Descriptor {
            do throws(Kernel.File.Open.Error) {

                var descriptor: Kernel.Descriptor = .invalid
                descriptor = try Kernel.File.Open.open(path: path.view, mode: mode, permissions: permissions, options: options)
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

        public func read(
            from descriptor: borrowing Kernel.Descriptor,
            into output: inout Span<Byte>.Output
        ) throws(File.System.IO.Error) -> Cardinal {
            do throws(Kernel.IO.Read.Error) {
                return try Kernel.IO.Read.read(descriptor, into: &output)
            } catch {
                throw .read(error)
            }
        }

        public func write(
            to descriptor: borrowing Kernel.Descriptor,
            from bytes: Span<Byte>
        ) throws(File.System.IO.Error) -> Cardinal {
            do throws(Kernel.IO.Write.Error) {
                return try Kernel.IO.Write.write(descriptor, from: bytes)
            } catch {
                throw .write(error)
            }
        }

        public func close(_ descriptor: consuming Kernel.Descriptor) {
            do throws(Kernel.Close.Error) {
                try Kernel.Close.close(consume descriptor)
            } catch {

            }
        }
    }
#endif
