#if Interface
    public import File_System
    public import Interface

    #if !os(Windows)
        public import Kernel_File
    #endif

    extension File.System {
        @Interface(inputConformances: ["Swift.Sendable"])
        public struct Writing: Writing.Interface, Sendable {
            public protocol Interface {
                func write(
                    _ bytes: [Byte],
                    to path: File.Path,
                    intermediates: File.System.Intermediates,
                    options: File.System.Write.Atomic.Options
                ) throws(File.System.Write.Atomic.Error)

                func delete(
                    at path: File.Path,
                    contents: File.System.Delete.Contents
                ) throws(File.System.Delete.Error)

                func copy(
                    from source: File.Path,
                    to destination: File.Path,
                    options: File.System.Copy.Options
                ) throws(File.System.Copy.Error)

                func move(
                    from source: File.Path,
                    to destination: File.Path,
                    options: File.System.Move.Options
                ) throws(File.System.Move.Error)
            }
        }
    }

    extension File.System.Writing {
        public static var system: Self {
            Self(
                write: { input throws(File.System.Write.Atomic.Error) in
                    try File.System.Write.Atomic.write(
                        input.bytes.span,
                        to: input.path,
                        intermediates: input.intermediates,
                        options: input.options
                    )
                },
                delete: { input throws(File.System.Delete.Error) in
                    try File.System.Delete.delete(at: input.path, contents: input.contents)
                },
                copy: { input throws(File.System.Copy.Error) in
                    try File.System.Copy.copy(from: input.source, to: input.destination, options: input.options)
                },
                move: { input throws(File.System.Move.Error) in
                    try File.System.Move.move(from: input.source, to: input.destination, options: input.options)
                }
            )
        }
    }
#endif
