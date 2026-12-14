#if Interface
    public import File_System
    public import Interface
    public import Kernel

    extension File.System {
        @Interface(inputConformances: ["Swift.Sendable"])
        public struct Reading: Reading.Interface, Sendable {
            public protocol Interface {
                func exists(at path: File.Path) -> Bool

                func info(
                    at path: File.Path,
                    links: File.System.Link.Resolution
                ) throws(POSIX.Kernel.File.Stats.Error) -> File.System.Metadata.Info

                func bytes(at path: File.Path) throws(File.System.Read.Full.Error) -> [Byte]

                func list(at directory: File.Directory) throws(File.Directory.Contents.Error) -> [File.Directory.Entry]
            }
        }
    }

    extension File.System.Reading {
        public static var system: Self {
            Self(
                exists: { input in File.System.Stat.exists(at: input.path) },
                info: { input throws(POSIX.Kernel.File.Stats.Error) in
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
