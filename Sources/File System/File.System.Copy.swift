import ISO_9899_String
public import Kernel

#if !os(Windows)
    public import Kernel_File
    internal import String
#endif

extension File.System {

    public enum Copy {}
}

extension File.System.Copy {

    public typealias Options = Kernel.File.Copy.Options

    public typealias Error = Kernel.File.Copy.Error
}

extension File.System.Copy {

    public static func copy(
        from source: borrowing File.Path,
        to destination: borrowing File.Path,
        options: Options = .init()
    ) throws(Error) {
        try Kernel.File.Copy.copy(
            from: source.view,
            to: destination.view,
            options: options
        )
    }
}

extension File.System.Copy {

    public static func recursive(
        from source: File.Path,
        to destination: File.Path,
        options: Options = .init()
    ) throws(Error) {
        try recursive(from: source, to: destination, special: .omitted, options: options)
    }

    internal static func recursive(
        from source: File.Path,
        to destination: File.Path,
        special: Special,
        options: Options
    ) throws(Error) {
        #if !os(Windows)
            try refuseOverlap(from: source, to: destination)
        #endif

        var folders: [Folder] = []
        try copyRecursive(from: source, to: destination, special: special, folders: &folders, options: options)

        guard options.attributes else { return }
        for folder in folders {
            setPermissions(folder.info, at: folder.path)
            setTimes(folder.info, at: folder.path)
        }
    }
}

extension File.System.Copy {

    private static func copyRecursive(
        from source: File.Path,
        to destination: File.Path,
        special: Special,
        folders: inout [Folder],
        options: Options
    ) throws(Error) {

        let sourceInfo: File.System.Metadata.Info
        do throws(Kernel.File.Stats.Error) {
            sourceInfo = try File.System.Stat.info(at: source)
        } catch {
            throw .sourceNotFound
        }

        guard sourceInfo.type == .directory else {
            try copy(from: source, to: destination, options: options)
            return
        }

        if File.System.Stat.exists(at: destination) {
            if !options.overwrite {
                throw .destinationExists
            }

            do throws(File.System.Delete.Error) {
                try File.System.Delete.delete(at: destination, contents: .deleted)
            } catch {
                throw .operation("Failed to remove existing destination: \(error)")
            }
        }

        do throws(File.System.Create.Directory.Error) {
            try File.System.Create.Directory.create(at: destination)
        } catch {
            throw .operation("Failed to create destination directory: \(error)")
        }

        var success = false
        defer {
            if !success {

                do throws(File.System.Delete.Error) {
                    try File.System.Delete.delete(at: destination, contents: .deleted)
                } catch {

                }
            }
        }

        let entries: [File.Directory.Entry]
        do throws(File.Directory.Contents.Error) {
            entries = try File.Directory.Contents.list(at: File.Directory(source))
        } catch {
            throw mapContentsError(error, source: source)
        }

        for entry in entries {

            let component = entry.name.entryComponent
            let sourcePath = entry.parent / component
            let destPath = destination / component

            switch entry.type {
            case .file:
                try copy(from: sourcePath, to: destPath, options: options)

            case .directory:
                try copyRecursive(from: sourcePath, to: destPath, special: special, folders: &folders, options: options)

            case .symbolicLink:
                if options.followSymlinks {

                    try copySymlinkTarget(
                        from: sourcePath,
                        to: destPath,
                        special: special,
                        folders: &folders,
                        options: options
                    )
                } else {

                    try copySymlinkRecursive(from: sourcePath, to: destPath)
                }

            case .other:

                #if os(Windows)
                    continue
                #else
                    if special == .refused { throw .specialFile }
                #endif
            }
        }

        folders.append(Folder(path: destination, info: sourceInfo))
        success = true
    }

    private static func copySymlinkTarget(
        from source: File.Path,
        to destination: File.Path,
        special: Special,
        folders: inout [Folder],
        options: Options
    ) throws(Error) {

        let info: File.System.Metadata.Info
        do throws(Kernel.File.Stats.Error) {
            info = try File.System.Stat.info(at: source)
        } catch {

            throw .sourceNotFound
        }

        switch info.type {
        case .directory:
            try copyRecursive(from: source, to: destination, special: special, folders: &folders, options: options)

        case .regular:
            try copy(from: source, to: destination, options: options)

        default:

            #if os(Windows)
                break
            #else
                if special == .refused { throw .specialFile }
            #endif
        }
    }
}

#if !os(Windows)
    extension File.System.Copy {

        private static func copySymlinkRecursive(
            from source: File.Path,
            to destination: File.Path
        ) throws(Error) {

            let targetPath: File.Path
            do throws(Kernel.Link.Symbolic.Error) {
                let target = try Kernel.Link.Symbolic.target(at: source.view)
                targetPath = File.Path(copying: target.view)
            } catch {
                throw .operation("symlink read failed: \(error)")
            }

            do throws(Kernel.Link.Symbolic.Error) {
                try Kernel.Link.Symbolic.create(
                    target: targetPath.view,
                    at: destination.view
                )
            } catch {
                throw .operation("symlink create failed: \(error)")
            }
        }
    }
#else
    extension File.System.Copy {

        private static func copySymlinkRecursive(
            from source: File.Path,
            to destination: File.Path
        ) throws(Error) {

            try copy(from: source, to: destination, options: .init(followSymlinks: false))
        }
    }
#endif

extension File.System.Copy {

    private static func setPermissions(_ info: File.System.Metadata.Info, at destination: File.Path) {
        #if !os(Windows)
            do throws(Kernel.File.Attributes.Error) {
                try Kernel.File.Attributes.set(info.permissions.kernel, at: destination.view)
            } catch {}
        #endif
    }

    private static func setTimes(_ info: File.System.Metadata.Info, at destination: File.Path) {
        #if !os(Windows)
            do throws(Kernel.File.Times.Error) {
                try Kernel.File.Times.set(
                    access: info.times.access,
                    modification: info.times.modification,
                    at: destination.view
                )
            } catch {}
        #endif
    }
}

#if !os(Windows)
    extension File.System.Copy {

        private static func refuseOverlap(
            from source: File.Path,
            to destination: File.Path
        ) throws(Error) {
            guard let from = identity(of: source), from.type == .directory else { return }
            let to = identity(of: destination)
            if let to, from.isSameItem(as: to) { throw .sameItem }
            if try holders(of: destination).contains(where: from.isSameItem) { throw .nestedItem }
            if let to, try holders(of: source).contains(where: to.isSameItem) { throw .nestedItem }
        }

        private static func identity(of path: File.Path) -> File.System.Metadata.Info? {
            do throws(Kernel.File.Stats.Error) {
                return try File.System.Stat.info(at: path)
            } catch {
                return nil
            }
        }

        private static func holders(of path: File.Path) throws(Error) -> [File.System.Metadata.Info] {
            var folder = path
            while identity(of: folder)?.type != .directory {
                guard folder != "." else { return [] }
                folder = folder.parent ?? "."
            }
            var holders: [File.System.Metadata.Info] = []
            var spelling = Swift.String(folder)
            while let info = identity(of: folder) {
                if let below = holders.last, below.isSameItem(as: info) { break }
                holders.append(info)
                spelling += "/.."
                do throws(Path::Path.Error) {
                    folder = try File.Path(validating: spelling)
                } catch {
                    throw .operation("Failed to look above \(spelling): \(error)")
                }
            }
            return holders
        }
    }

    extension File.System.Metadata.Info {
        fileprivate func isSameItem(as other: Self) -> Bool {
            device == other.device && inode == other.inode
        }
    }
#endif

extension File.System.Copy {

    internal static func mapContentsError(
        _ error: File.Directory.Contents.Error,
        source: File.Path
    ) -> File.System.Copy.Error {
        switch error {
        case .pathNotFound:
            return .sourceNotFound

        case .permissionDenied:
            return .permissionDenied

        case .notADirectory:
            return .isDirectory

        case .readFailed(_, let message):
            return .operation("Directory read failed: \(message)")
        }
    }
}
