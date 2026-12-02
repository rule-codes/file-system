public import Kernel
import ISO_9899_String

extension File.System.Link.Read.Target {
    public enum Error: Swift.Error, Sendable {

        case stat(Kernel.File.Stats.Error)

        case readlink(Kernel.Link.Symbolic.Error)

        case notASymlink(File.Path)
    }
}
