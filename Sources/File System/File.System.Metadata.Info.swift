public import Kernel

extension File.System.Metadata {

    public struct Info: Sendable {

        public let size: Kernel.File.Size

        public let permissions: Permissions

        public let owner: Ownership

        /// When the file was last read, written and changed.
        public let time: Time

        public let type: Kind

        public let inode: Kernel.Inode

        public let device: Kernel.Device

        public let linkCount: Kernel.Link.Count

        public init(
            size: Kernel.File.Size,
            permissions: Permissions,
            owner: Ownership,
            time: Time,
            type: Kind,
            inode: Kernel.Inode,
            device: Kernel.Device,
            linkCount: Kernel.Link.Count
        ) {
            self.size = size
            self.permissions = permissions
            self.owner = owner
            self.time = time
            self.type = type
            self.inode = inode
            self.device = device
            self.linkCount = linkCount
        }
    }
}

extension File.System.Metadata.Info {

    /// The three times a file system keeps for a file.
    public struct Time: Sendable {

        /// When the file's data was last read (`st_atime`).
        public let access: Kernel.Time

        /// When the file's data was last written (`st_mtime`).
        public let modification: Kernel.Time

        /// When the file's data or metadata last changed (`st_ctime`).
        public let change: Kernel.Time

        public init(access: Kernel.Time, modification: Kernel.Time, change: Kernel.Time) {
            self.access = access
            self.modification = modification
            self.change = change
        }
    }
}

extension File.System.Metadata.Info {

    @available(
        *,
        deprecated,
        message:
            "rewrite: .init(size: $0, permissions: $1, owner: $2, time: .init(access: $3, modification: $4, change: $5), type: $6, inode: $7, device: $8, linkCount: $9)"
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
            time: Time(access: accessTime, modification: modificationTime, change: changeTime),
            type: type,
            inode: inode,
            device: device,
            linkCount: linkCount
        )
    }

    @available(*, deprecated, renamed: "time.access")
    public var accessTime: Kernel.Time { time.access }

    @available(*, deprecated, renamed: "time.modification")
    public var modificationTime: Kernel.Time { time.modification }

    @available(*, deprecated, renamed: "time.change")
    public var changeTime: Kernel.Time { time.change }
}
