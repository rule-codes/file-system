public import Kernel

extension File.System.Write.Streaming {

    public struct Context: ~Copyable, Sendable {

        public var descriptor: Kernel.Descriptor

        public let destination: Destination

        public let durability: File.System.Write.Durability

        public let isAtomic: Bool

        public let strategy: Atomic.Strategy?

        public init(
            descriptor: consuming Kernel.Descriptor,
            destination: Destination,
            durability: File.System.Write.Durability,
            isAtomic: Bool,
            strategy: Atomic.Strategy?
        ) {
            self.descriptor = consume descriptor
            self.destination = destination
            self.durability = durability
            self.isAtomic = isAtomic
            self.strategy = strategy
        }
    }
}

extension File.System.Write.Streaming.Context {

    borrowing func write(
        chunk span: borrowing Swift.Span<Byte>
    ) throws(File.System.Write.Error) {
        try File.System.Write.writeAll(span, to: descriptor)
    }

    borrowing func sync() throws(File.System.Write.Error) {
        try File.System.Write.syncFile(descriptor, durability: durability)
    }
}

extension File.System.Write.Streaming.Context: Swift.Equatable {}
extension File.System.Write.Streaming.Context: Swift.Hashable {}
