import Kernel

extension File.System.Write {

    public enum Durability: UInt8, Sendable, Equatable {

        case full = 0

        case dataOnly = 1

        case none = 2
    }
}

extension File.System.Write.Durability {

    internal var call: Call? {
        switch self {
        case .full: .fullFlush
        case .dataOnly: .dataSync
        case .none: nil
        }
    }
}
