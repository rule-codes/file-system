public import Kernel

extension File.System.Metadata {

    public struct Info: Sendable {

        public let size: Kernel.File.Size

        public let permissions: Permissions

        public let owner: Ownership

        public let times: Times

        public let type: Kind

        public let inode: Kernel.Inode

        public let device: Kernel.Device

        public let linkCount: Kernel.Link.Count

        public init(
            size: Kernel.File.Size,
            permissions: Permissions,
            owner: Ownership,
            times: Times,
            type: Kind,
            inode: Kernel.Inode,
            device: Kernel.Device,
            linkCount: Kernel.Link.Count
        ) {
            self.size = size
            self.permissions = permissions
            self.owner = owner
            self.times = times
            self.type = type
            self.inode = inode
            self.device = device
            self.linkCount = linkCount
        }
    }
}

extension File.System.Metadata.Info: Swift.Equatable {}
extension File.System.Metadata.Info: Swift.Hashable {}
