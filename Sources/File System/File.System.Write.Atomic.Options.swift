import Kernel
import Product_Macro

extension File.System.Write.Atomic {

    @Memberwise
    public struct Options: Sendable {

        public var strategy: Strategy = .replaceExisting

        public var durability: File.System.Write.Durability = .full

        public var preservation: Preservation = .permissions

        public var ownership: Ownership = .ignore

        public var permissions: File.System.Metadata.Permissions?
    }
}

extension File.System.Write.Atomic.Options: Swift.Equatable {}
extension File.System.Write.Atomic.Options: Swift.Hashable {}
