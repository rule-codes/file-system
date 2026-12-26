import Kernel

extension File.System.Write.Atomic {

    public struct Options: Sendable {

        public var strategy: Strategy

        public var durability: File.System.Write.Durability

        public var preservation: Preservation

        public var ownership: Ownership

        public var permissions: File.System.Metadata.Permissions?

        public init(
            strategy: Strategy = .replaceExisting,
            durability: File.System.Write.Durability = .full,
            preservation: Preservation = .permissions,
            ownership: Ownership = .ignore,
            permissions: File.System.Metadata.Permissions? = nil
        ) {
            self.strategy = strategy
            self.durability = durability
            self.preservation = preservation
            self.ownership = ownership
            self.permissions = permissions
        }
    }
}

extension File.System.Write.Atomic.Options: Swift.Equatable {}
extension File.System.Write.Atomic.Options: Swift.Hashable {}
