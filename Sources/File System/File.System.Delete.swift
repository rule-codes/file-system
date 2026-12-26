public import Kernel

extension File.System {

    public enum Delete {}
}

extension File.System.Delete {

    public static func delete(
        at path: borrowing File.Path,
        contents: Contents = .kept
    ) throws(Error) {

        let stats: Kernel.File.Stats
        do throws(Kernel.File.Stats.Error) {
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
    ) throws(Kernel.File.Stats.Error) -> Kernel.File.Stats {
        try Kernel.File.Stats.lget(path: path.view)
    }

    @usableFromInline
    internal static func unlink(at path: File.Path) throws(Error) {
        #if os(Windows)
            if Microsoft.Windows32.Kernel.File.isDirectory(path: path) { return try rmdir(at: path) }
        #endif
        do throws(Kernel.File.Delete.Error) {
            #if os(Windows)
                try settled { (error: Kernel.File.Delete.Error) in
                    guard case .permission = error else { return false }
                    return true
                } step: { () throws(Kernel.File.Delete.Error) in
                    do throws(Kernel.File.Delete.Error) {
                        try remove(path)
                    } catch {
                        guard case .permission = error, clearReadOnly(path) else { throw error }
                        try remove(path)
                    }
                }
            #else
                try remove(path)
            #endif
        } catch {
            throw .unlink(error)
        }
    }

    private static func remove(_ path: File.Path) throws(Kernel.File.Delete.Error) {
        try Kernel.File.Delete.delete(path.view)
    }

    #if os(Windows)
        private static func settled<Value, Failure: Swift.Error>(
            refused: (Failure) -> Bool,
            step: () throws(Failure) -> Value
        ) throws(Failure) -> Value {
            for milliseconds in [1, 2, 4, 8, 16, 32, 64] {
                do throws(Failure) {
                    return try step()
                } catch {
                    guard refused(error) else { throw error }
                    Kernel.Thread.sleep(.milliseconds(milliseconds))
                }
            }
            return try step()
        }

        private static func clearReadOnly(_ path: File.Path) -> Bool {
            do throws(Kernel.File.Attributes.Error) {
                try Kernel.File.Attributes.set(Kernel.File.Permissions(rawValue: 0o600), at: path.view)
                return true
            } catch {
                return false
            }
        }
    #endif

    @usableFromInline
    internal static func rmdir(at path: File.Path) throws(Error) {
        do throws(Kernel.Directory.Remove.Error) {
            #if os(Windows)
                try settled { (error: Kernel.Directory.Remove.Error) in
                    error == .permission
                } step: { () throws(Kernel.Directory.Remove.Error) in
                    try Kernel.Directory.Remove.remove(path.view)
                }
            #else
                try Kernel.Directory.Remove.remove(path.view)
            #endif
        } catch {
            throw .rmdir(error)
        }
    }

    @usableFromInline
    internal static func deleteRecursive(
        at path: File.Path
    ) throws(Error) {

        let stream: Kernel.Directory.Stream
        do throws(Kernel.Directory.Error) {
            #if os(Windows)
                stream = try settled { (error: Kernel.Directory.Error) in
                    error == .permission
                } step: { () throws(Kernel.Directory.Error) in
                    try Kernel.Directory.open(at: path.view)
                }
            #else
                stream = try Kernel.Directory.open(at: path.view)
            #endif
        } catch {
            throw .directory(error)
        }
        do {
            defer { stream.close() }

            while true {
                let entry: Kernel.Directory.Entry?
                do throws(Kernel.Directory.Error) {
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

                do throws(Error) {
                    if case .directory = entry.type {
                        try deleteRecursive(at: childPath)
                    } else {
                        try unlink(at: childPath)
                    }
                } catch  where error.isNotFound {
                    continue
                }
            }
        }

        try rmdir(at: path)
    }
}
