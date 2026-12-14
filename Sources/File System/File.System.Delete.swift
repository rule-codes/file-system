public import Kernel

extension File.System {

    public enum Delete {}
}

extension File.System.Delete {

    public static func delete(
        at path: borrowing File.Path,
        contents: Contents = .kept
    ) throws(Error) {

        let stats: POSIX.Kernel.File.Stats
        do throws(POSIX.Kernel.File.Stats.Error) {
            stats = try lstat(path)
        } catch {
            throw .stat(error)
        }

        if case .link = stats.type {

            try unlink(at: path)
            return
        }

        let isDirectory = stats.type == .directory

        if isDirectory {
            if contents == .deleted {
                try deleteRecursive(at: path)
            } else {

                try rmdir(at: path)
            }
        } else {

            try unlink(at: path)
        }
    }

    @usableFromInline
    internal static func lstat(
        _ path: File.Path
    ) throws(POSIX.Kernel.File.Stats.Error) -> POSIX.Kernel.File.Stats {
        try POSIX.Kernel.File.Stats.lget(path: path.view)
    }

    @usableFromInline
    internal static func unlink(at path: File.Path) throws(Error) {
        do throws(POSIX.Kernel.File.Delete.Error) {
            try remove(path)
        } catch {
            #if os(Windows)
                guard case .permission = error, clearReadOnly(path) else { throw .unlink(error) }
                do throws(Windows.Kernel.File.Delete.Error) {
                    try remove(path)
                } catch {
                    throw .unlink(error)
                }
            #else
                throw .unlink(error)
            #endif
        }
    }

    private static func remove(_ path: File.Path) throws(POSIX.Kernel.File.Delete.Error) {
        try POSIX.Kernel.File.Delete.delete(path.view)
    }

    #if os(Windows)
        private static func clearReadOnly(_ path: File.Path) -> Bool {
            do throws(Windows.Kernel.File.Attributes.Error) {
                try Windows.Kernel.File.Attributes.set(Windows.Kernel.File.Permissions(rawValue: 0o600), at: path.view)
                return true
            } catch {
                return false
            }
        }
    #endif

    @usableFromInline
    internal static func rmdir(at path: File.Path) throws(Error) {
        do throws(POSIX.Kernel.Directory.Remove.Error) {
            try POSIX.Kernel.Directory.Remove.remove(path.view)
        } catch {
            throw .rmdir(error)
        }
    }

    @usableFromInline
    internal static func deleteRecursive(
        at path: File.Path
    ) throws(Error) {

        let stream: POSIX.Kernel.Directory.Stream
        do throws(POSIX.Kernel.Directory.Error) {
            stream = try POSIX.Kernel.Directory.open(at: path.view)
        } catch {
            throw .directory(error)
        }
        do {
            defer { stream.close() }

            while true {
                let entry: POSIX.Kernel.Directory.Entry?
                do throws(POSIX.Kernel.Directory.Error) {
                    entry = try stream.next()
                } catch {
                    throw .directory(error)
                }

                guard let entry else {
                    break
                }

                if entry.isDotOrDotDot {
                    continue
                }

                let childPath = path / File.Name(from: entry).entryComponent

                if case .directory = entry.type {
                    try deleteRecursive(at: childPath)
                } else {
                    try unlink(at: childPath)
                }
            }
        }

        try rmdir(at: path)
    }
}
