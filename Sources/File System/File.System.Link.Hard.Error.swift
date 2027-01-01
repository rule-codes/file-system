public import Kernel

extension File.System.Link.Hard {
    public enum Error: Swift.Error {

        case link(Kernel.Link.Error)
    }
}

extension File.System.Link.Hard.Error: Swift.Equatable {}

extension File.System.Link.Hard.Error: Swift.Hashable {}
