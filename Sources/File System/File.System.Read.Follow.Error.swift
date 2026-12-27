public import Kernel

extension File.System.Read.Follow {

    public enum Error: Swift.Error, Sendable, Equatable {

        case stat(Kernel.File.Stats.Error)

        case read(File.System.Read.Range.Error)
    }
}
