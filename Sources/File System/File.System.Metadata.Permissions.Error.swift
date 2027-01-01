import Binary
public import Kernel

extension File.System.Metadata.Permissions {
    public enum Error: Swift.Error {

        case stat(Kernel.File.Stats.Error)

        case chmod(Kernel.File.Attributes.Error)
    }
}

extension File.System.Metadata.Permissions.Error: Swift.Equatable {}

extension File.System.Metadata.Permissions.Error: Swift.Hashable {}
