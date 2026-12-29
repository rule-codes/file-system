import Kernel

extension File.System.Write.Durability {

    internal enum Call: Sendable, Equatable {

        case fullFlush

        case dataSync
    }
}
