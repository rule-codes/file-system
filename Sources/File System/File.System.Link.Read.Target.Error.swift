import ISO_9899_String
public import Kernel

extension File.System.Link.Read.Target {
    public enum Error: Swift.Error {

        case stat(Kernel.File.Stats.Error)

        case readlink(Kernel.Link.Symbolic.Error)

        case notASymlink(File.Path)
    }
}

extension File.System.Link.Read.Target.Error: Swift.Equatable {}

extension File.System.Link.Read.Target.Error: Swift.Hashable {}
