import Binary
public import Kernel

extension File.System.Metadata.Permissions {
    public enum Error: Swift.Error, Sendable {

        case stat(POSIX.Kernel.File.Stats.Error)

        case chmod(POSIX.Kernel.File.Attributes.Error)
    }
}
