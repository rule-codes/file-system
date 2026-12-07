#if Interface
    public import File_System
    public import Interface
    public import Kernel

    extension File.System {
        /// Changing what is at a path as something asked for: "put this here, take that away".
        /// `File.System.Writing.system` answers on the file system; a test answers with a value it made itself.
        /// Each call blocks its thread until the file system has answered.
        @Interface(inputConformances: ["Swift.Sendable"])
        public struct Writing: Writing.Interface, Sendable {
            public protocol Interface {
                /// `bytes` as the whole file at `path`: a reader sees the file as it was or as it is now, never a
                /// part of it.
                func write(
                    _ bytes: [Byte],
                    to path: File.Path,
                    intermediates: File.System.Intermediates,
                    options: File.System.Write.Atomic.Options
                ) throws(File.System.Write.Atomic.Error)

                /// Takes away what is at `path`.
                func delete(
                    at path: File.Path,
                    contents: File.System.Delete.Contents
                ) throws(File.System.Delete.Error)

                /// A copy of the file at `source`, at `destination`.
                func copy(
                    from source: File.Path,
                    to destination: File.Path,
                    options: File.System.Copy.Options
                ) throws(File.System.Copy.Error)

                /// What is at `source`, now at `destination`.
                func move(
                    from source: File.Path,
                    to destination: File.Path,
                    options: File.System.Move.Options
                ) throws(File.System.Move.Error)
            }
        }
    }

    extension File.System.Writing {
        /// Writing answered by the file system of this machine.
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
