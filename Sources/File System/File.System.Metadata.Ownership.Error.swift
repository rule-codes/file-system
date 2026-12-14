import Binary
public import Kernel

extension File.System.Metadata.Ownership {
    public enum Error: Swift.Error, Sendable {

        case stat(POSIX.Kernel.File.Stats.Error)

        case chown(POSIX.Kernel.File.Chown.Error)
    }
}
