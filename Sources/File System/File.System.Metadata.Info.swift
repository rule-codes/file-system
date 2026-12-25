public import Kernel
internal import Product_Macro

extension File.System.Metadata {

    @Memberwise
    public struct Info: Sendable {

        public let size: Kernel.File.Size

        public let permissions: Permissions

        public let owner: Ownership

        public let times: Times

        public let type: Kind

        public let inode: Kernel.Inode

        public let device: Kernel.Device

        public let linkCount: Kernel.Link.Count
    }
}

extension File.System.Metadata.Info: Swift.Equatable {}
extension File.System.Metadata.Info: Swift.Hashable {}
