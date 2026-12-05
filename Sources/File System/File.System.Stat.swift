public import Kernel

extension File.System {

    public enum Stat {}
}

extension File.System.Stat {

    @inlinable
    public static func info(
        at path: borrowing File.Path,
        links: File.System.Link.Resolution = .followed
    ) throws(Kernel.File.Stats.Error) -> File.System.Metadata.Info {
        let stats =
            links == .followed
            ? try Kernel.File.Stats.get(path: path.view)
            : try Kernel.File.Stats.lget(path: path.view)
        return makeInfo(from: stats)
    }

    @inlinable
    public static func exists(at path: borrowing File.Path) -> Bool {
        do throws(Kernel.File.Stats.Error) {
            _ = try Kernel.File.Stats.get(path: path.view)
            return true
        } catch {
            return false
        }
    }
}

extension File.System.Stat {

    @usableFromInline
    internal static func makeInfo(from stats: Kernel.File.Stats) -> File.System.Metadata.Info {
        let fileType: File.System.Metadata.Kind
        switch stats.type {
        case .regular:
            fileType = .regular

        case .directory:
            fileType = .directory

        case .link:
            fileType = .symbolicLink

        case .device(.block):
            fileType = .blockDevice

        case .device(.character):
            fileType = .characterDevice

        case .fifo:
            fileType = .fifo

        case .socket:
            fileType = .socket

        case .unknown:
            fileType = .regular
        }

        return File.System.Metadata.Info(
            size: stats.size,
            permissions: File.System.Metadata.Permissions(stats.permissions),
            owner: File.System.Metadata.Ownership(uid: stats.uid, gid: stats.gid),
            times: File.System.Metadata.Info.Times(
                access: stats.accessTime,
                modification: stats.modificationTime,
                change: stats.changeTime
            ),
            type: fileType,
            inode: stats.inode,
            device: stats.device,
            linkCount: stats.linkCount
        )
    }
}

extension File.System.Stat {

    public static func isFile(at path: borrowing File.Path) -> Bool {
        let info: File.System.Metadata.Info
        do throws(Kernel.File.Stats.Error) {
            info = try Self.info(at: path)
        } catch {
            return false
        }
        return info.type == .regular
    }

    public static func isDirectory(at path: borrowing File.Path) -> Bool {
        let info: File.System.Metadata.Info
        do throws(Kernel.File.Stats.Error) {
            info = try Self.info(at: path)
        } catch {
            return false
        }
        return info.type == .directory
    }

    public static func isSymlink(at path: borrowing File.Path) -> Bool {
        let info: File.System.Metadata.Info
        do throws(Kernel.File.Stats.Error) {
            info = try Self.info(at: path, links: .unfollowed)
        } catch {
            return false
        }
        return info.type == .symbolicLink
    }
}

extension File.System.Stat {

    @available(*, deprecated, message: "rewrite: info(at: $0, links: $1 ? .followed : .unfollowed)")
    @inlinable
    public static func info(
        at path: borrowing File.Path,
        followSymlinks: Bool
    ) throws(Kernel.File.Stats.Error) -> File.System.Metadata.Info {
        try info(at: path, links: followSymlinks ? .followed : .unfollowed)
    }
}
