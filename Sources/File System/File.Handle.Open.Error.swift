public import Kernel

extension File.Handle.Open {
    public enum Error<ClosureError: Swift.Error>: Swift.Error, Sendable {

        case open(POSIX.Kernel.File.Open.Error)

        case operation(ClosureError)

        case close(POSIX.Kernel.Close.Error)
    }
}
