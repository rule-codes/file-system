public import Kernel

extension File.System.Metadata {

    public struct Info: Sendable {

        public let size: POSIX.Kernel.File.Size

        public let permissions: Permissions

        public let owner: Ownership

        public let times: Times

        public let type: Kind

        public let inode: POSIX.Kernel.Inode

        public let device: POSIX.Kernel.Device

        public let linkCount: POSIX.Kernel.Link.Count

        public init(
            size: POSIX.Kernel.File.Size,
            permissions: Permissions,
            owner: Ownership,
            times: Times,
            type: Kind,
            inode: POSIX.Kernel.Inode,
            device: POSIX.Kernel.Device,
            linkCount: POSIX.Kernel.Link.Count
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
