#if Interface
    public import File_System
    public import Interface
    public import Kernel

    extension File.System {
        /// Looking at what is at a path as something asked for: "what is here, what does it hold". Nothing asked
        /// through it changes a file. `File.System.Reading.system` answers from the file system; a test answers with
        /// a value it made itself. Each call blocks its thread until the file system has answered.
        @Interface(inputConformances: ["Swift.Sendable"])
        public struct Reading: Reading.Interface, Sendable {
            public protocol Interface {
                /// Whether a file or a directory is at `path`, a link followed.
                func exists(at path: File.Path) -> Bool

                /// What is at `path`: its kind, size, times and permissions.
                func info(
                    at path: File.Path,
                    links: File.System.Link.Resolution
                ) throws(Kernel.File.Stats.Error) -> File.System.Metadata.Info

                /// The whole file at `path`, as bytes.
                func bytes(at path: File.Path) throws(File.System.Read.Full.Error) -> [Byte]

                /// The entries of `directory`, without `.` and `..`.
                func list(at directory: File.Directory) throws(File.Directory.Contents.Error) -> [File.Directory.Entry]
            }
        }
    }

    extension File.System.Reading {
        /// Reading answered by the file system of this machine.
        public static var system: Self {
            Self(
                exists: { input in File.System.Stat.exists(at: input.path) },
                info: { input throws(Kernel.File.Stats.Error) in
                    try File.System.Stat.info(at: input.path, links: input.links)
                },
                bytes: { input throws(File.System.Read.Full.Error) in try File.System.Read.Full.bytes(at: input.path) },
                list: { input throws(File.Directory.Contents.Error) in
                    try File.Directory.Contents.list(at: input.directory)
                }
            )
        }
    }
#endif
