public import Kernel

extension File.System.Metadata {

    public struct Info: Sendable {

        public let size: Kernel.File.Size

        public let permissions: Permissions

        public let owner: Ownership

        /// When the file was last read, written and changed.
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

extension File.System.Metadata.Info {

    @available(
        *,
        deprecated,
        message: "rewrite: .init(size: $0, permissions: $1, owner: $2, times: .init(access: $3, modification: $4, change: $5), type: $6, inode: $7, device: $8, linkCount: $9)"
    )
    public init(
        size: Kernel.File.Size,
        permissions: File.System.Metadata.Permissions,
        owner: File.System.Metadata.Ownership,
        accessTime: Kernel.Time,
        modificationTime: Kernel.Time,
        changeTime: Kernel.Time,
        type: File.System.Metadata.Kind,
        inode: Kernel.Inode,
        device: Kernel.Device,
        linkCount: Kernel.Link.Count
    ) {
        self.init(
            size: size,
            permissions: permissions,
            owner: owner,
            times: Times(access: accessTime, modification: modificationTime, change: changeTime),
            type: type,
            inode: inode,
            device: device,
            linkCount: linkCount
        )
    }

    @available(*, deprecated, renamed: "times.access")
    public var accessTime: Kernel.Time { times.access }

    @available(*, deprecated, renamed: "times.modification")
    public var modificationTime: Kernel.Time { times.modification }

    @available(*, deprecated, renamed: "times.change")
    public var changeTime: Kernel.Time { times.change }
}

extension File.System.Metadata.Info {
    @available(*, deprecated, renamed: "times")
    public var time: Times { times }

    @available(*, deprecated, renamed: "init(size:permissions:owner:times:type:inode:device:linkCount:)")
    public init(
        size: Kernel.File.Size,
        permissions: File.System.Metadata.Permissions,
        owner: File.System.Metadata.Ownership,
        time: Times,
        type: File.System.Metadata.Kind,
        inode: Kernel.Inode,
        device: Kernel.Device,
        linkCount: Kernel.Link.Count
    ) {
        self.init(
            size: size,
            permissions: permissions,
            owner: owner,
            times: time,
            type: type,
            inode: inode,
            device: device,
            linkCount: linkCount
        )
    }
}
