#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import File_System
    import IO
    import Testing
    import Thread

    extension Allocations {

        // CEILING: A directory holds its path: one allocation.
        @Test
        func `File.Directory.init(validating:) holds its path`() {
            let text: Swift.String = "/usr/local/bin"
            Self.record("File.Directory.init(validating:)", expected: 1) {
                do {
                    Benchmark.consume(try File.Directory(validating: text))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: A path owns its bytes: one allocation.
        @Test
        func `File.Path.Temporary.directory makes a path`() {
            Self.record("File.Path.Temporary.directory", expected: 1) {
                do {
                    Benchmark.consume(try File.Path.Temporary.directory)
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: A path owns its bytes: one allocation.
        @Test
        func `File.Path.Temporary.unique(prefix:suffix:) makes a path`() {
            Self.record("File.Path.Temporary.unique(prefix:suffix:)", expected: 1) {
                do {
                    Benchmark.consume(try File.Path.Temporary.unique(prefix: "a"))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: A path owns its bytes: one allocation.
        @Test
        func `File.Path.Temporary.deterministic(prefix:key:suffix:) makes a path`() {
            Self.record("File.Path.Temporary.deterministic(prefix:key:suffix:)", expected: 1) {
                do {
                    Benchmark.consume(try File.Path.Temporary.deterministic(prefix: "a", key: "b", suffix: "c"))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: A path owns its bytes: one allocation.
        @Test
        func `File.Path.Application.support makes a path`() {
            Self.record("File.Path.Application.support", expected: 1) {
                do {
                    Benchmark.consume(try File.Path.Application.support)
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: A path owns its bytes: one allocation.
        @Test(.timeLimit(.minutes(1)))
        func `File.System.Canonical.resolve(_:) makes a path`() {
            let path: File.Path = "/usr"
            Self.record("File.System.Canonical.resolve(_:)", expected: 1) {
                do {
                    Benchmark.consume(try File.System.Canonical.resolve(path))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: The capabilities hold the actor that answers them: one allocation.
        @Test(.timeLimit(.minutes(1)))
        func `IO.default(on:) holds its actor`() {
            let executor = Thread.Executor()
            Self.record("IO.default(on:)", expected: 1) {
                Benchmark.consume(IO.`default`(on: executor))
            }
        }

        // CEILING: The capabilities hold the actor that answers them: one allocation.
        @Test(.timeLimit(.minutes(1)))
        func `IO.blocking(on:) holds its actor`() {
            let executor = Thread.Executor()
            Self.record("IO.blocking(on:)", expected: 1) {
                Benchmark.consume(IO.blocking(on: executor))
            }
        }

        // CEILING: The value's serialized bytes and the temporary file's path: two allocations.
        @Test(.timeLimit(.minutes(1)))
        func `File.System.Write.Atomic.write(_:to:) serializes and names a temporary file`() {
            let path: File.Path = "allocations-atomic"
            let value = File.Directory.Entry.Kind.file
            Self.record(
                "File.System.Write.Atomic.write(_: S, to: File.Path, intermediates: File.System.Intermediates, options: Options)",
                expected: 2
            ) {
                do {
                    Benchmark.consume(try File.System.Write.Atomic.write(value, to: path))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: The value's serialized bytes and the temporary file's path: two allocations.
        @Test
        func `Binary.Serializable.write(to: File.Path) serializes and names a temporary file`() {
            let path: File.Path = "allocations-serializable-path"
            let value = File.Directory.Entry.Kind.file
            Self.record(
                "Binary.Serializable.write(to: File.Path, intermediates: File.System.Intermediates, options: File.System.Write.Atomic.Options)",
                expected: 2
            ) {
                do {
                    Benchmark.consume(try value.write(to: path))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: The value's serialized bytes and the temporary file's path: two allocations.
        @Test
        func `Binary.Serializable.write(to: File) serializes and names a temporary file`() {
            let file = File("allocations-serializable-file")
            let value = File.Directory.Entry.Kind.file
            Self.record(
                "Binary.Serializable.write(to: File, intermediates: File.System.Intermediates, options: File.System.Write.Atomic.Options)",
                expected: 2
            ) {
                do {
                    Benchmark.consume(try value.write(to: file))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: The value's serialized bytes: one allocation.
        @Test(.timeLimit(.minutes(1)))
        func `File.System.Write.Append.append(_:to:) serializes the value`() {
            let path: File.Path = "allocations-append"
            let value = File.Directory.Entry.Kind.file
            Self.record(
                "File.System.Write.Append.append(_: S, to: File.Path, options: File.System.Create.Options)",
                expected: 1
            ) {
                do {
                    Benchmark.consume(try File.System.Write.Append.append(value, to: path))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: The temporary file's path, which the write's context holds until the rename: one allocation.
        @Test(.timeLimit(.minutes(1)))
        func `File.System.Write.Streaming.write(_: [Byte], to:) names a temporary file`() {
            let path: File.Path = "allocations-streaming-array"
            let bytes: [Byte] = [Byte(1)]
            Self.record(
                "File.System.Write.Streaming.write(_: [Byte], to: File.Path, intermediates: File.System.Intermediates, options: Options)",
                expected: 1
            ) {
                do {
                    Benchmark.consume(try File.System.Write.Streaming.write(bytes, to: path))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: The temporary file's path, which the write's context holds until the rename: one allocation.
        @Test(.timeLimit(.minutes(1)))
        func `File.System.Write.Streaming.write(_: ArraySlice, to:) names a temporary file`() {
            let path: File.Path = "allocations-streaming-slice"
            let bytes: ArraySlice<Byte> = [Byte(1)]
            Self.record(
                "File.System.Write.Streaming.write(_: ArraySlice<Byte>, to: File.Path, intermediates: File.System.Intermediates, options: Options)",
                expected: 1
            ) {
                do {
                    Benchmark.consume(try File.System.Write.Streaming.write(bytes, to: path))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: The temporary file's path, which the write's context holds until the rename: one allocation.
        @Test(.timeLimit(.minutes(1)))
        func `File.System.Write.Streaming.write(_: Chunks, to:) names a temporary file`() {
            let path: File.Path = "allocations-streaming-chunks"
            let chunks: [[Byte]] = [[Byte(1)]]
            Self.record(
                "File.System.Write.Streaming.write(_: Chunks, to: File.Path, intermediates: File.System.Intermediates, options: Options)",
                expected: 1
            ) {
                do {
                    Benchmark.consume(try File.System.Write.Streaming.write(chunks, to: path))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: The file's bytes: one allocation.
        @Test(.timeLimit(.minutes(1)))
        func `File.System.Read.Full.bytes(at:) reads into the array it returns`() {
            let path: File.Path = "allocations-read-bytes"
            do { try File(path).write.atomic(contentsOf: [Byte(1)]) } catch { Issue.record("the file was not written") }
            Self.record("File.System.Read.Full.bytes(at:)", expected: 1) {
                do {
                    Benchmark.consume(try File.System.Read.Full.bytes(at: path))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: The file's bytes, which the body borrows: one allocation.
        @Test(.timeLimit(.minutes(1)))
        func `File.System.Read.Full.read(from:body:) lends the one array it read`() {
            let path: File.Path = "allocations-read-body"
            do { try File(path).write.atomic(contentsOf: [Byte(1)]) } catch { Issue.record("the file was not written") }
            Self.record("File.System.Read.Full.read(from:body:)", expected: 1) {
                do {
                    Benchmark.consume(try File.System.Read.Full.read(from: path) { span in span.count })
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }

        // CEILING: The range's bytes: one allocation.
        @Test(.timeLimit(.minutes(1)))
        func `File.System.Read.Range.bytes(at:from:count:) reads into the array it returns`() {
            let path: File.Path = "allocations-read-range"
            do { try File(path).write.atomic(contentsOf: [Byte(1)]) } catch { Issue.record("the file was not written") }
            Self.record("File.System.Read.Range.bytes(at:from:count:)", expected: 1) {
                do {
                    Benchmark.consume(try File.System.Read.Range.bytes(at: path, from: 0, count: 1))
                } catch {
                    Issue.record("the counted call threw")
                }
            }
        }
    }
#endif
