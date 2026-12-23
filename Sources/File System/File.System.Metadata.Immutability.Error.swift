#if canImport(Darwin)

    public import Kernel
    public import Kernel_File

    extension File.System.Metadata.Immutability {

        public typealias Error = Kernel.File.Flags.Error
    }

#elseif os(Linux)

    public import Kernel
    public import Kernel_File

    extension File.System.Metadata.Immutability {

        public typealias Error = Kernel.File.Statx.Error
    }

#endif
