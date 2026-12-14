import ISO_9899_String
public import Kernel

extension File.System.Link.Read.Target {
    public enum Error: Swift.Error, Sendable {

        case stat(POSIX.Kernel.File.Stats.Error)

        case readlink(POSIX.Kernel.Link.Symbolic.Error)

        case notASymlink(File.Path)
    }
}
